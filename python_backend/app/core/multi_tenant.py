from contextvars import ContextVar
from typing import Optional
from fastapi import Request, HTTPException
from starlette.middleware.base import BaseHTTPMiddleware
from sqlalchemy import MetaData
from sqlalchemy.orm import Session

from .config import settings

# Context variable to carry tenant_id through the request lifecycle
_tenant_id: ContextVar[Optional[int]] = ContextVar("tenant_id", default=None)
_tenant_schema: ContextVar[Optional[str]] = ContextVar("tenant_schema", default=None)


def get_current_tenant_id() -> Optional[int]:
    """Returns the tenant ID for the current request, or None."""
    return _tenant_id.get()


def get_current_tenant_schema() -> Optional[str]:
    return _tenant_schema.get()


class TenantNotFoundError(Exception):
    pass


class MultiTenantMiddleware(BaseHTTPMiddleware):
    """
    Extracts tenant context from:
      1. X-Tenant-ID header (multi-university/multi-campus)
      2. Subdomain mapping (future)
      3. JWT 'tenant_id' claim (for authenticated requests)
    Stores in ContextVar for downstream usage.
    """

    async def dispatch(self, request: Request, call_next):
        tenant_id: Optional[int] = None

        # 1. Header-based (for initial tenants)
        header_id = request.headers.get("X-Tenant-ID")
        if header_id:
            try:
                tenant_id = int(header_id)
            except (ValueError, TypeError):
                pass

        # 2. JWT claim (for authenticated users)
        if tenant_id is None:
            auth = request.headers.get("Authorization", "")
            if auth.startswith("Bearer "):
                try:
                    import jwt as pyjwt
                    payload = pyjwt.decode(
                        auth[7:],
                        settings.SECRET_KEY,
                        algorithms=[settings.ALGORITHM],
                    )
                    tid = payload.get("tenant_id")
                    if tid is not None:
                        tenant_id = int(tid)
                except Exception:
                    pass

        # 3. Subdomain-based (for cloud multi-tenant)
        if tenant_id is None:
            host = request.headers.get("Host", "")
            parts = host.split(".")
            if len(parts) >= 2:
                subdomain = parts[0]
                if subdomain and subdomain not in ("www", "localhost", "app"):
                    tenant_id = hash(subdomain) % 10000

        token = _tenant_id.set(tenant_id)
        try:
            response = await call_next(request)
            return response
        finally:
            _tenant_id.reset(token)


def add_tenant_filter(query, model, db: Session):
    """Applies tenant filter to a SQLAlchemy query if tenant_id is set."""
    tid = get_current_tenant_id()
    if tid is not None and hasattr(model, "tenant_id"):
        return query.filter(model.tenant_id == tid)
    return query


def get_allowed_origins():
    """Returns CORS origins for the current tenant."""
    return settings.TRUSTED_ORIGINS
