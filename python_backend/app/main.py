import asyncio
import logging
from contextlib import asynccontextmanager
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from slowapi import _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
import os

from .core.config import settings
from .core.database import engine, Base
from .api.router import api_router
from .core.security_middleware import (
    CSRFSecurityMiddleware,
    RequestSizeLimitMiddleware,
    TokenBlacklistMiddleware,
    limiter,
)
from .core.plugin_loader import plugin_loader
from .core.multi_tenant import MultiTenantMiddleware, get_current_tenant_id

logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Startup / shutdown lifecycle for the entire application."""
    # ── STARTUP ──────────────────────────────────────────────
    logger.info("=" * 50)
    logger.info("Starting Enterprise AI Attendance System")

    # 1. Plugin discovery and initialization
    if settings.PLUGIN_ENABLED:
        plugin_loader.discover_local("app/core/plugins")
        count = await plugin_loader.initialize_all()
        logger.info(f"Plugins loaded: {count} / {len(plugin_loader.plugins)}")
        for router in plugin_loader.routers:
            app.include_router(router, prefix=settings.API_V1_STR)
            logger.info(f"Plugin router registered: {router.prefix}")

    logger.info("System ready")
    logger.info("=" * 50)
    yield
    # ── SHUTDOWN ─────────────────────────────────────────────
    await plugin_loader.shutdown_all()
    logger.info("System shutdown complete")


# Try to automatically create tables if they do not exist
try:
    Base.metadata.create_all(bind=engine)
    logger.info("MySQL tables verified/created successfully.")
except Exception as e:
    logger.warning(f"Error during automatic table creation: {e}")

app = FastAPI(
    title=settings.PROJECT_NAME,
    version=settings.AI_VERSION,
    openapi_url=f"{settings.API_V1_STR}/openapi.json",
    lifespan=lifespan,
)

# ── Middleware Stack (outer → inner) ───────────────────────────

# CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.TRUSTED_ORIGINS if settings.CSRF_ENABLED else ["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Multi-Tenancy (extracts tenant context per request)
if settings.MULTI_TENANT_ENABLED:
    app.add_middleware(MultiTenantMiddleware)

# Security middleware
app.add_middleware(TokenBlacklistMiddleware)
app.add_middleware(RequestSizeLimitMiddleware)
if settings.CSRF_ENABLED:
    app.add_middleware(CSRFSecurityMiddleware)

# Rate limit handler
app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

# ── Static Files ──────────────────────────────────────────────
if os.path.exists(settings.UPLOAD_DIR):
    app.mount("/uploads", StaticFiles(directory=settings.UPLOAD_DIR), name="uploads")

# ── Core API Router ───────────────────────────────────────────
app.include_router(api_router, prefix=settings.API_V1_STR)


@app.get("/")
def root():
    tenant = get_current_tenant_id()
    return {
        "message": "Welcome to the Enterprise AI University Attendance System API",
        "docs": "/docs",
        "health": f"{settings.API_V1_STR}/system/health",
        "tenant_id": tenant,
        "plugins_loaded": list(plugin_loader.plugins.keys()),
    }


@app.get("/system/plugins")
def list_plugins():
    """Return all registered plugins and their status."""
    return {
        "total": len(plugin_loader.plugins),
        "plugins": [
            {
                "name": p.manifest.name,
                "version": p.manifest.version,
                "description": p.manifest.description,
            }
            for p in plugin_loader.plugins.values()
        ],
    }
