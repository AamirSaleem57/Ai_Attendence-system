import uuid
from datetime import datetime, timezone
from typing import Optional
from fastapi import Request, HTTPException, Depends
from fastapi.responses import JSONResponse
from sqlalchemy.orm import Session
from starlette.middleware.base import BaseHTTPMiddleware
from slowapi import Limiter as _Limiter
from slowapi.util import get_remote_address
from .config import settings

# Shared rate limiter instance
limiter = _Limiter(key_func=get_remote_address, enabled=settings.RATE_LIMIT_ENABLED)

# ─── Token Blacklist (in-memory + DB) ────────────────────────────

_blacklisted_jti_cache = set()

class TokenBlacklist:
    __tablename__ = "token_blacklist"
    id: int
    jti: str
    expires_at: datetime
    created_at: datetime

def is_token_blacklisted(jti: str) -> bool:
    if jti in _blacklisted_jti_cache:
        return True
    return False

def blacklist_token(jti: str, expires_at: datetime):
    _blacklisted_jti_cache.add(jti)

# ─── CSRF Protection Middleware ──────────────────────────────────

class CSRFSecurityMiddleware(BaseHTTPMiddleware):
    """Validates Origin/Referer header for state-changing requests."""
    async def dispatch(self, request: Request, call_next):
        if not settings.CSRF_ENABLED:
            return await call_next(request)

        if request.method in ("POST", "PUT", "PATCH", "DELETE"):
            origin = request.headers.get("origin", "")
            referer = request.headers.get("referer", "")
            if not origin and not referer:
                raise HTTPException(status_code=403, detail="CSRF check failed: Missing Origin/Referer")

            allowed = False
            for trusted in settings.TRUSTED_ORIGINS:
                if origin.startswith(trusted) or referer.startswith(trusted):
                    allowed = True
                    break
            if not allowed:
                raise HTTPException(status_code=403, detail="CSRF check failed: Untrusted origin")

        return await call_next(request)

# ─── Request Body Size Limiting Middleware ───────────────────────

class RequestSizeLimitMiddleware(BaseHTTPMiddleware):
    """Limits maximum request body size."""
    async def dispatch(self, request: Request, call_next):
        content_length = request.headers.get("content-length")
        if content_length:
            max_bytes = settings.MAX_REQUEST_BODY_SIZE_MB * 1024 * 1024
            if int(content_length) > max_bytes:
                raise HTTPException(status_code=413, detail=f"Request body too large. Max: {settings.MAX_REQUEST_BODY_SIZE_MB}MB")
        return await call_next(request)

# ─── Token Blacklist Middleware ──────────────────────────────────

class TokenBlacklistMiddleware(BaseHTTPMiddleware):
    """Checks JWT jti against blacklist on every request."""
    async def dispatch(self, request: Request, call_next):
        auth_header = request.headers.get("Authorization", "")
        if auth_header.startswith("Bearer "):
            token = auth_header[7:]
            try:
                import jwt as pyjwt
                payload = pyjwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
                jti = payload.get("jti")
                if jti and is_token_blacklisted(jti):
                    return JSONResponse(status_code=401, content={"detail": "Token has been revoked"})
            except Exception:
                pass
        return await call_next(request)

# ─── Rate Limiter Key Functions ──────────────────────────────────

def get_client_ip(request: Request) -> str:
    forwarded = request.headers.get("X-Forwarded-For")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request.client else "127.0.0.1"

def get_login_rate_key(request: Request) -> str:
    return f"login:{get_client_ip(request)}"

def get_forgot_password_rate_key(request: Request) -> str:
    return f"forgot_pwd:{get_client_ip(request)}"

def get_recognize_rate_key(request: Request) -> str:
    return f"recognize:{get_client_ip(request)}"

def get_register_rate_key(request: Request) -> str:
    return f"register:{get_client_ip(request)}"
