from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional


@dataclass
class IntegrationConfig:
    """Configuration for an external system integration."""
    name: str
    version: str
    base_url: Optional[str] = None
    api_key: Optional[str] = None
    enabled: bool = True
    extra: Dict[str, Any] = field(default_factory=dict)


class BaseIntegration(ABC):
    """Interface every external-system integration must implement."""

    config: IntegrationConfig

    def __init__(self, config: IntegrationConfig):
        self.config = config

    @abstractmethod
    async def test_connection(self) -> bool:
        """Verify credentials and connectivity."""

    @abstractmethod
    async def sync_outbound(self, entity_type: str, data: Dict) -> Dict:
        """Push data to external system. Returns {success, external_id, errors}."""

    @abstractmethod
    async def sync_inbound(self, entity_type: str, filters: Dict = None) -> List[Dict]:
        """Pull data from external system."""

    @abstractmethod
    async def handle_webhook(self, payload: Dict) -> Dict:
        """Process incoming webhook from the external system."""


class IntegrationRegistry:
    """Central registry for all system integrations."""

    def __init__(self):
        self._integrations: Dict[str, BaseIntegration] = {}

    def register(self, name: str, integration: BaseIntegration) -> None:
        self._integrations[name] = integration

    def get(self, name: str) -> Optional[BaseIntegration]:
        return self._integrations.get(name)

    def list(self) -> List[str]:
        return list(self._integrations.keys())

    async def sync_all_outbound(self, entity_type: str, data: Dict) -> Dict[str, Dict]:
        results = {}
        for name, integration in self._integrations.items():
            if integration.config.enabled:
                try:
                    results[name] = await integration.sync_outbound(entity_type, data)
                except Exception as e:
                    results[name] = {"success": False, "error": str(e)}
        return results

    async def sync_all_inbound(self, entity_type: str) -> Dict[str, List[Dict]]:
        results = {}
        for name, integration in self._integrations.items():
            if integration.config.enabled:
                try:
                    results[name] = await integration.sync_inbound(entity_type)
                except Exception as e:
                    results[name] = []
        return results


integration_registry = IntegrationRegistry()
