import hashlib
import os
import uuid
import base64
import json
import re
from datetime import datetime, timedelta, timezone
from typing import Union, Any, List, Optional
import jwt
from passlib.context import CryptContext
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.kdf.hkdf import HKDF
from .config import settings

# Setup password context
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")

# ─── AES-256-GCM Face Embedding Encryption ───────────────────────

def _derive_encryption_key() -> bytes:
    """Derive a 256-bit AES-GCM key from the configured secret key."""
    hkdf = HKDF(
        algorithm=hashes.SHA256(),
        length=32,
        salt=None,
        info=b"face-embedding-encryption-key",
    )
    return hkdf.derive(settings.FACE_ENCRYPTION_SALT.encode("utf-8") if hasattr(settings, "FACE_ENCRYPTION_SALT") else settings.SECRET_KEY.encode("utf-8"))

def encrypt_embedding(embedding_vector: List[float]) -> str:
    """Encrypt a face embedding list into base64 ciphertext (AES-256-GCM)."""
    key = _derive_encryption_key()
    aesgcm = AESGCM(key)
    nonce = os.urandom(12)
    plaintext = json.dumps(embedding_vector).encode("utf-8")
    ciphertext = aesgcm.encrypt(nonce, plaintext, None)
    # nonce + ciphertext, base64-encoded
    return base64.b64encode(nonce + ciphertext).decode("utf-8")

def decrypt_embedding(encrypted_str: str) -> List[float]:
    """Decrypt a base64 ciphertext back into a face embedding list."""
    key = _derive_encryption_key()
    aesgcm = AESGCM(key)
    raw = base64.b64decode(encrypted_str)
    nonce, ciphertext = raw[:12], raw[12:]
    plaintext = aesgcm.decrypt(nonce, ciphertext, None)
    return json.loads(plaintext.decode("utf-8"))

# ─── XSS Prevention ─────────────────────────────────────────────

_XSS_PATTERNS = [
    (re.compile(r"<script[^>]*>.*?</script>", re.IGNORECASE | re.DOTALL), ""),
    (re.compile(r"javascript\s*:", re.IGNORECASE), ""),
    (re.compile(r"on\w+\s*=\s*['\"][^'\"]*['\"]", re.IGNORECASE), ""),
    (re.compile(r"on\w+\s*=\s*\S+", re.IGNORECASE), ""),
    (re.compile(r"<[^>]*\s+style\s*=\s*['\"][^'\"]*(?:expression|javascript|vbscript)[^'\"]*['\"]", re.IGNORECASE), ""),
    (re.compile(r"<\s*(?:script|iframe|embed|object|form|input|textarea|button|select|option|optgroup|datalist|keygen|isindex|marquee|applet|meta|link|base|style|svg|math)\s", re.IGNORECASE), ""),
    (re.compile(r"&#\d{2,};"), ""),  # hex/octal HTML entities used for obfuscation
    (re.compile(r"\\x[0-9a-fA-F]{2}"), ""),  # hex escapes
]

def sanitize_text(text: Optional[str]) -> Optional[str]:
    """Strip XSS vectors from user-submitted text strings."""
    if not text:
        return text
    for pattern, replacement in _XSS_PATTERNS:
        text = pattern.sub(replacement, text)
    return text.strip()

def sanitize_dict(data: dict) -> dict:
    """Recursively sanitize all string values in a dict."""
    result = {}
    for key, value in data.items():
        if isinstance(value, str):
            result[key] = sanitize_text(value)
        elif isinstance(value, dict):
            result[key] = sanitize_dict(value)
        elif isinstance(value, list):
            result[key] = [sanitize_text(v) if isinstance(v, str) else v for v in value]
        else:
            result[key] = value
    return result

def verify_password(plain_password: str, hashed_password: str) -> bool:
    """Verify a plain password against a hash, with MD5 backward-compatibility."""
    # Check if existing hash is MD5 (32 characters hex)
    if len(hashed_password) == 32:
        md5_hash = hashlib.md5(plain_password.encode('utf-8')).hexdigest()
        return md5_hash == hashed_password
    
    try:
        return pwd_context.verify(plain_password, hashed_password)
    except Exception:
        return False

def get_password_hash(password: str) -> str:
    """Hash password using bcrypt."""
    return pwd_context.hash(password)

def create_access_token(subject: Union[str, Any], expires_delta: timedelta = None) -> str:
    """Generate a JWT access token with unique jti."""
    if expires_delta:
        expire = datetime.now(timezone.utc) + expires_delta
    else:
        expire = datetime.now(timezone.utc) + timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)
    
    to_encode = {
        "exp": expire,
        "sub": str(subject),
        "type": "access",
        "jti": str(uuid.uuid4()),
        "iat": datetime.now(timezone.utc),
    }
    encoded_jwt = jwt.encode(to_encode, settings.SECRET_KEY, algorithm=settings.ALGORITHM)
    return encoded_jwt

def create_refresh_token(subject: Union[str, Any], expires_delta: timedelta = None) -> str:
    """Generate a JWT refresh token with unique jti."""
    if expires_delta:
        expire = datetime.now(timezone.utc) + expires_delta
    else:
        expire = datetime.now(timezone.utc) + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)
        
    to_encode = {
        "exp": expire,
        "sub": str(subject),
        "type": "refresh",
        "jti": str(uuid.uuid4()),
        "iat": datetime.now(timezone.utc),
    }
    encoded_jwt = jwt.encode(to_encode, settings.SECRET_KEY, algorithm=settings.ALGORITHM)
    return encoded_jwt

def decode_token(token: str) -> dict:
    """Decode a JWT token, raises error if expired/invalid."""
    try:
        decoded = jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
        return decoded
    except jwt.ExpiredSignatureError:
        raise jwt.PyJWTError("Token has expired")
    except jwt.InvalidTokenError:
        raise jwt.PyJWTError("Invalid token")
