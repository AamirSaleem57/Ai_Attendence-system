import os
import base64
import uuid
import time
from typing import Dict, Tuple, Optional
from jose import jwt
from ..core.config import settings

class FileService:
    """
    Secure file management service that abstracts the underlying storage.
    Ensures absolute file paths are hidden behind token-verified virtual URLs.
    """
    @staticmethod
    def save_base64_file(base64_str: str, original_name: str, category: str) -> str:
        """
        Saves a base64 encoded file into the designated uploads directory category.
        Returns a unique reference token (UUID string).
        """
        if "," in base64_str:
            base64_str = base64_str.split(",")[1]
            
        # Extract file extension
        ext = os.path.splitext(original_name)[1]
        if not ext:
            ext = ".bin" # Fallback binary
            
        file_uuid = str(uuid.uuid4())
        unique_filename = f"{file_uuid}{ext}"
        
        # Save file under category subfolder
        category_dir = os.path.join(settings.UPLOAD_DIR, category)
        os.makedirs(category_dir, exist_ok=True)
        
        file_path = os.path.join(category_dir, unique_filename)
        
        file_data = base64.b64decode(base64_str)
        with open(file_path, "wb") as f:
            f.write(file_data)
            
        # Return unique relative identifier
        return f"{category}/{unique_filename}"

    @staticmethod
    def generate_secure_token(file_relative_path: str, user_id: int) -> str:
        """
        Generate a short-lived token authorizing access to a specific file.
        """
        payload = {
            "sub": file_relative_path,
            "user_id": user_id,
            "exp": time.time() + 300 # Valid for 5 minutes
        }
        return jwt.encode(payload, settings.SECRET_KEY, algorithm=settings.ALGORITHM)

    @staticmethod
    def verify_secure_token(token: str) -> Optional[str]:
        """
        Verify secure link token. Returns the relative file path if valid.
        """
        try:
            payload = jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
            if payload.get("exp", 0) < time.time():
                return None
            return payload.get("sub")
        except Exception:
            return None

    @staticmethod
    def resolve_physical_path(relative_path: str) -> Tuple[bool, str]:
        """
        Resolves a relative storage path (e.g. 'profiles/xyz.jpg') to an absolute physical path.
        Prevents directory traversal vulnerabilities.
        """
        safe_path = os.path.normpath(relative_path)
        if safe_path.startswith("..") or safe_path.startswith("/") or safe_path.startswith("\\"):
            return False, ""
            
        abs_path = os.path.abspath(os.path.join(settings.UPLOAD_DIR, safe_path))
        
        # Ensure it resides inside the upload directory limit
        if not abs_path.startswith(os.path.abspath(settings.UPLOAD_DIR)):
            return False, ""
            
        if not os.path.exists(abs_path):
            return False, ""
            
        return True, abs_path

# Singleton instance
file_service = FileService()
