import os
from pydantic_settings import BaseSettings

class Settings(BaseSettings):
    API_V1_STR: str = "/api/v1"
    PROJECT_NAME: str = "Enterprise AI Smart Attendance & Academic Management System"

    # JWT Config
    SECRET_KEY: str = os.getenv("JWT_SECRET", "super-secret-key-change-in-production-129847120938")
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60
    REFRESH_TOKEN_EXPIRE_DAYS: int = 7

    # Database Settings
    DB_USER: str = os.getenv("DB_USER", "root")
    DB_PASSWORD: str = os.getenv("DB_PASSWORD", "")
    DB_HOST: str = os.getenv("DB_HOST", "localhost")
    DB_PORT: str = os.getenv("DB_PORT", "3306")
    DB_NAME: str = os.getenv("DB_NAME", "ai_attendance_db")

    @property
    def DATABASE_URL(self) -> str:
        # Utilizing pymysql connector
        return f"mysql+pymysql://{self.DB_USER}:{self.DB_PASSWORD}@{self.DB_HOST}:{self.DB_PORT}/{self.DB_NAME}"

    # AI Model Settings
    AI_VERSION: str = "2.0.0"  # Upgraded: SCRFD detection, blink/mask/glasses, low-light, anti-spoof v2
    MODEL_DIR: str = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "ai_models")
    KNOWN_FACES_DIR: str = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "known_faces")
    UPLOAD_DIR: str = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "uploads")

    # AI Default Thresholds (Will sync with database settings table)
    BLUR_THRESHOLD: float = 100.0
    LIGHTING_MIN: int = 45
    LIGHTING_MAX: int = 225
    LIVENESS_THRESHOLD: float = 0.5
    RECOGNITION_THRESHOLD: float = 0.50  # Lower cosine distance = higher similarity threshold (e.g. 0.50 maximum distance, which translates to >=50% confidence)

    # ─── Face Encryption ────────────────────────────────────────
    FACE_ENCRYPTION_SALT: str = os.getenv("FACE_ENCRYPTION_SALT", "face-embedding-salt-change-me")

    # ─── Rate Limiting ────────────────────────────────────────────
    RATE_LIMIT_ENABLED: bool = os.getenv("RATE_LIMIT_ENABLED", "true").lower() == "true"
    RATE_LIMIT_LOGIN: str = os.getenv("RATE_LIMIT_LOGIN", "10/minute")
    RATE_LIMIT_FORGOT_PASSWORD: str = os.getenv("RATE_LIMIT_FORGOT_PASSWORD", "3/15minute")
    RATE_LIMIT_RECOGNIZE: str = os.getenv("RATE_LIMIT_RECOGNIZE", "30/minute")
    RATE_LIMIT_GENERAL: str = os.getenv("RATE_LIMIT_GENERAL", "120/minute")
    RATE_LIMIT_REGISTER: str = os.getenv("RATE_LIMIT_REGISTER", "5/minute")

    # ─── HTTPS / SSL ──────────────────────────────────────────────
    SSL_ENABLED: bool = os.getenv("SSL_ENABLED", "false").lower() == "true"
    SSL_KEYFILE: str = os.getenv("SSL_KEYFILE", "ssl/key.pem")
    SSL_CERTFILE: str = os.getenv("SSL_CERTFILE", "ssl/cert.pem")

    # ─── CSRF Protection ──────────────────────────────────────────
    CSRF_ENABLED: bool = os.getenv("CSRF_ENABLED", "false").lower() == "true"
    TRUSTED_ORIGINS: list = os.getenv("TRUSTED_ORIGINS", "http://localhost:8000,http://localhost:3000,http://localhost:5173,http://localhost:8080").split(",")

    # ─── Session / Token ─────────────────────────────────────────
    MAX_CONCURRENT_SESSIONS_PER_USER: int = int(os.getenv("MAX_CONCURRENT_SESSIONS", "10"))
    TOKEN_BLACKLIST_CLEANUP_HOURS: int = int(os.getenv("TOKEN_BLACKLIST_CLEANUP_HOURS", "24"))

    # ─── Request Limits ───────────────────────────────────────────
    MAX_REQUEST_BODY_SIZE_MB: int = int(os.getenv("MAX_REQUEST_BODY_SIZE_MB", "10"))

    # ─── Plugin System ─────────────────────────────────────────────
    PLUGIN_ENABLED: bool = os.getenv("PLUGIN_ENABLED", "true").lower() == "true"
    PLUGIN_DIRS: str = os.getenv("PLUGIN_DIRS", "app.core.plugins")

    # ─── Multi-Tenancy ─────────────────────────────────────────────
    MULTI_TENANT_ENABLED: bool = os.getenv("MULTI_TENANT_ENABLED", "false").lower() == "true"
    DEFAULT_TENANT_ID: int = int(os.getenv("DEFAULT_TENANT_ID", "1"))

    # ─── Redis (for distributed rate limiting / event bus) ─────────
    REDIS_URL: str = os.getenv("REDIS_URL", "")

    # ─── External Integrations ─────────────────────────────────────
    INTEGRATIONS_ENABLED: bool = os.getenv("INTEGRATIONS_ENABLED", "false").lower() == "true"

    class Config:
        env_file = ".env"
        case_sensitive = True

settings = Settings()

# Make sure folders exist
os.makedirs(settings.MODEL_DIR, exist_ok=True)
os.makedirs(settings.KNOWN_FACES_DIR, exist_ok=True)
os.makedirs(settings.UPLOAD_DIR, exist_ok=True)
os.makedirs(os.path.join(settings.UPLOAD_DIR, "profiles"), exist_ok=True)
os.makedirs(os.path.join(settings.UPLOAD_DIR, "attachments"), exist_ok=True)
# SSL directory
if settings.SSL_ENABLED:
    os.makedirs(os.path.dirname(settings.SSL_KEYFILE) or ".", exist_ok=True)
