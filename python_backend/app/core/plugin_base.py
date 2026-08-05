from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from typing import Dict, List, Optional, Type
from fastapi import APIRouter


@dataclass
class PluginManifest:
    """Metadata every plugin must declare."""
    name: str
    version: str
    description: str
    author: str = "unknown"
    dependencies: List[str] = field(default_factory=list)
    config_schema: Optional[Dict] = None  # JSON Schema for plugin configuration


class BasePlugin(ABC):
    """Every attendance-related plugin (QR, RFID, Fingerprint, NFC, etc.) extends this."""

    manifest: PluginManifest
    config: Dict = {}

    @abstractmethod
    async def initialize(self) -> bool:
        """Called once on startup. Return False to disable plugin."""

    @abstractmethod
    async def shutdown(self) -> None:
        """Called on graceful shutdown."""

    def get_routes(self) -> Optional[APIRouter]:
        """Override to provide FastAPI routes. Auto-registered by plugin_loader."""
        return None

    def get_event_handlers(self) -> Dict[str, List[str]]:
        """Return {event_name: [handler_method_name, ...]} to subscribe via EventBus."""
        return {}


class BaseAuthPlugin(BasePlugin):
    """Plugin that provides an alternative authentication method."""


class BaseAttendanceMethodPlugin(BasePlugin):
    """Plugin that provides an attendance marking method (face, QR, RFID, etc.)."""

    @abstractmethod
    async def mark_attendance(self, data: Dict) -> Dict:
        """Core attendance marking logic. Returns {success, student_id, confidence, ...}."""


class BaseIntegrationPlugin(BasePlugin):
    """Plugin that syncs data with an external system (ERP, LMS, Google Classroom, etc.)."""

    @abstractmethod
    async def sync_outbound(self, entity_type: str, data: Dict) -> Dict:
        """Push data to the external system."""

    @abstractmethod
    async def sync_inbound(self, entity_type: str) -> List[Dict]:
        """Pull data from the external system."""
