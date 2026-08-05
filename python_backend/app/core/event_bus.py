import asyncio
import logging
from collections import defaultdict
from typing import Any, Callable, Coroutine, Dict, List, Optional, Set

logger = logging.getLogger(__name__)


class EventBus:
    """
    Simple pub/sub event bus for loose coupling between modules.

    Events are strings like:
      "attendance.marked"         – payload: {student_id, session_id, method, confidence}
      "student.registered"        – payload: {student_id, user_id}
      "notification.sent"         – payload: {notification_id, target_type, target_id}
      "face.embedding.updated"    – payload: {student_id, version}
      "sync.completed"            – payload: {integration_name, entity_type, count}
      "ai.prediction.ready"       – payload: {student_id, prediction_type, result}
    """

    def __init__(self):
        self._sync_handlers: Dict[str, List[Callable]] = defaultdict(list)
        self._async_handlers: Dict[str, List[Callable]] = defaultdict(list)

    def subscribe(self, event: str, handler: Callable) -> None:
        """Register a handler (sync or async) for an event."""
        if asyncio.iscoroutinefunction(handler):
            self._async_handlers[event].append(handler)
        else:
            self._sync_handlers[event].append(handler)

    def unsubscribe(self, event: str, handler: Callable) -> None:
        """Remove a previously registered handler."""
        self._sync_handlers[event] = [h for h in self._sync_handlers[event] if h is not handler]
        self._async_handlers[event] = [h for h in self._async_handlers[event] if h is not handler]

    def emit(self, event: str, **payload: Any) -> None:
        """Fire event synchronously (for simple listeners)."""
        for handler in self._sync_handlers.get(event, []):
            try:
                handler(payload)
            except Exception as exc:
                logger.error(f"EventBus sync handler error for {event}: {exc}")

    async def emit_async(self, event: str, **payload: Any) -> None:
        """Fire event asynchronously. Does NOT await handlers (fire-and-forget)."""
        for handler in self._sync_handlers.get(event, []):
            try:
                handler(payload)
            except Exception as exc:
                logger.error(f"EventBus sync handler error for {event}: {exc}")

        for handler in self._async_handlers.get(event, []):
            try:
                asyncio.ensure_future(handler(payload))
            except Exception as exc:
                logger.error(f"EventBus async handler error for {event}: {exc}")

    def clear(self) -> None:
        self._sync_handlers.clear()
        self._async_handlers.clear()


# Singleton
event_bus = EventBus()
