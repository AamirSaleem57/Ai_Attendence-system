import importlib
import inspect
import pkgutil
import sys
from pathlib import Path
from typing import Dict, List, Optional, Type
from fastapi import APIRouter
from loguru import logger

from .config import settings
from .plugin_base import BasePlugin
from .event_bus import event_bus


class PluginLoader:
    """Discovers, validates, and manages all plugins."""

    def __init__(self):
        self._plugins: Dict[str, BasePlugin] = {}
        self._routers: List[APIRouter] = []

    def discover(self, *plugin_package_paths: str) -> Dict[str, BasePlugin]:
        """Scan package paths for BasePlugin subclasses and instantiate them."""
        for pkg_path in plugin_package_paths:
            try:
                pkg = importlib.import_module(pkg_path)
                for _, modname, is_pkg in pkgutil.walk_packages(
                    pkg.__path__, prefix=f"{pkg_path}.",
                ):
                    if is_pkg:
                        continue
                    try:
                        mod = importlib.import_module(modname)
                        self._register_from_module(mod)
                    except Exception as exc:
                        logger.warning(f"Plugin {modname} failed to load: {exc}")
            except ImportError:
                logger.warning(f"Plugin package {pkg_path} not found, skipping")

        return self._plugins

    def discover_local(self, directory: str) -> Dict[str, BasePlugin]:
        """Load plugins from a local directory (for development / custom plugins)."""
        path = Path(directory)
        if not path.is_dir():
            return {}

        sys.path.insert(0, str(path.parent))
        for pyfile in path.glob("*.py"):
            if pyfile.name.startswith("_"):
                continue
            modname = f"{path.name}.{pyfile.stem}"
            try:
                mod = importlib.import_module(modname)
                self._register_from_module(mod)
            except Exception as exc:
                logger.warning(f"Local plugin {pyfile.name} failed: {exc}")

        return self._plugins

    def _register_from_module(self, mod):
        """Scan module for BasePlugin subclasses and instantiate."""
        for _, obj in inspect.getmembers(mod):
            if (
                inspect.isclass(obj)
                and issubclass(obj, BasePlugin)
                and obj is not BasePlugin
                and not inspect.isabstract(obj)
            ):
                instance = obj()
                if instance.manifest.name in self._plugins:
                    logger.warning(
                        f"Duplicate plugin {instance.manifest.name}, skipping"
                    )
                    continue
                self._plugins[instance.manifest.name] = instance
                logger.info(
                    f"Discovered plugin: {instance.manifest.name} v{instance.manifest.version}"
                )

    async def initialize_all(self) -> int:
        """Call initialize() on every plugin. Returns success count."""
        success = 0
        for name, plugin in self._plugins.items():
            try:
                ok = await plugin.initialize()
                if ok:
                    success += 1
                    # Subscribe event handlers
                    for event, handlers in plugin.get_event_handlers().items():
                        for handler_name in handlers:
                            handler = getattr(plugin, handler_name, None)
                            if handler and callable(handler):
                                event_bus.subscribe(event, handler)
                    # Collect routes
                    router = plugin.get_routes()
                    if router:
                        self._routers.append(router)
                else:
                    logger.warning(f"Plugin {name} initialize() returned False")
            except Exception as exc:
                logger.error(f"Plugin {name} initialize() error: {exc}")
        return success

    async def shutdown_all(self) -> None:
        for plugin in self._plugins.values():
            try:
                await plugin.shutdown()
            except Exception as exc:
                logger.warning(f"Plugin shutdown error: {exc}")

    @property
    def routers(self) -> List[APIRouter]:
        return self._routers

    @property
    def plugins(self) -> Dict[str, BasePlugin]:
        return self._plugins

    def get(self, name: str) -> Optional[BasePlugin]:
        return self._plugins.get(name)


# Singleton
plugin_loader = PluginLoader()
