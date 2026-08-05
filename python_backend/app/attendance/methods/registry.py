from abc import ABC, abstractmethod
from dataclasses import dataclass
from typing import Any, Dict, List, Optional


@dataclass
class AttendanceResult:
    """Standard result for any attendance marking method."""
    success: bool
    student_id: Optional[int] = None
    confidence: float = 0.0
    method: str = "unknown"
    message: str = ""
    raw_data: Optional[Dict] = None


class BaseAttendanceMethod(ABC):
    """Interface for an attendance marking strategy (face, QR, RFID, fingerprint, NFC)."""

    method_name: str
    priority: int = 10  # Lower = preferred when multiple methods available

    @abstractmethod
    async def process(self, data: Dict, context: Dict = None) -> AttendanceResult:
        """Process attendance data. Returns standardized result."""

    def get_config_schema(self) -> Optional[Dict]:
        """Return JSON Schema for this method's configuration."""
        return None


class AttendanceMethodRegistry:
    """Holds all registered attendance methods. Methods can be chained (fallback)."""

    def __init__(self):
        self._methods: Dict[str, BaseAttendanceMethod] = {}

    def register(self, method: BaseAttendanceMethod) -> None:
        self._methods[method.method_name] = method

    def get(self, name: str) -> Optional[BaseAttendanceMethod]:
        return self._methods.get(name)

    def list(self) -> List[str]:
        return list(self._methods.keys())

    async def process_with_fallback(
        self, data: Dict, preferred: str = None
    ) -> AttendanceResult:
        """Try preferred method first, then fall back to others by priority."""
        methods = sorted(
            self._methods.values(),
            key=lambda m: (0 if m.method_name == preferred else 1, m.priority),
        )
        for method in methods:
            try:
                result = await method.process(data)
                if result.success:
                    return result
            except Exception:
                continue
        return AttendanceResult(success=False, message="No method matched")

    async def process_all(self, data: Dict) -> Dict[str, AttendanceResult]:
        """Run all methods in parallel and return results."""
        import asyncio

        async def _run(method: BaseAttendanceMethod):
            try:
                return method.method_name, await method.process(data)
            except Exception as e:
                return method.method_name, AttendanceResult(
                    success=False, message=str(e)
                )

        results = await asyncio.gather(
            *[_run(m) for m in self._methods.values()]
        )
        return dict(results)


attendance_method_registry = AttendanceMethodRegistry()
