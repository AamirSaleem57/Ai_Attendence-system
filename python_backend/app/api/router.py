"""Unified API router — core routes + auto-discovered plugin routes."""
from fastapi import APIRouter
from .v1 import auth, admin, teacher, student, academic, system, notifications, legacy

api_router = APIRouter()

# Core module routers
api_router.include_router(auth.router)
api_router.include_router(admin.router)
api_router.include_router(teacher.router)
api_router.include_router(student.router)
api_router.include_router(academic.router)
api_router.include_router(system.router)
api_router.include_router(notifications.router)
api_router.include_router(legacy.router)

# Plugin routers are registered in main.py via plugin_loader.routers
# after plugin initialization during the lifespan startup hook.
