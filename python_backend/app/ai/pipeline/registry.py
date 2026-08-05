from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional


@dataclass
class PipelineContext:
    """Shared context passed through all pipeline stages."""
    image: Optional[Any] = None           # numpy array (BGR)
    faces: List[Dict] = field(default_factory=list)
    embeddings: List[Any] = field(default_factory=list)
    quality_scores: Dict = field(default_factory=dict)
    metadata: Dict = field(default_factory=dict)
    results: Dict = field(default_factory=dict)
    errors: List[str] = field(default_factory=list)


class BasePipelineStage(ABC):
    """Single stage in the AI processing pipeline."""

    name: str = "base_stage"
    enabled: bool = True

    @abstractmethod
    async def process(self, ctx: PipelineContext) -> PipelineContext:
        """Process the context. Must return the (possibly modified) context."""


class Pipeline:
    """Ordered sequence of stages. New stages can be injected via config."""

    def __init__(self):
        self._stages: List[BasePipelineStage] = []

    def add_stage(self, stage: BasePipelineStage, index: int = None) -> None:
        if index is not None:
            self._stages.insert(index, stage)
        else:
            self._stages.append(stage)
        self._stages.sort(key=lambda s: getattr(s, "order", 5))

    def remove_stage(self, name: str) -> None:
        self._stages = [s for s in self._stages if s.name != name]

    async def run(self, ctx: PipelineContext) -> PipelineContext:
        for stage in self._stages:
            if not stage.enabled:
                continue
            try:
                ctx = await stage.process(ctx)
            except Exception as e:
                ctx.errors.append(f"{stage.name}: {e}")
                if getattr(stage, "fatal", False):
                    break
        return ctx

    def list_stages(self) -> List[str]:
        return [s.name for s in self._stages if s.enabled]


class PipelineRegistry:
    """Manages multiple named pipelines (face_recognition, liveness, prediction, etc.)."""

    def __init__(self):
        self._pipelines: Dict[str, Pipeline] = {}

    def register(self, name: str, pipeline: Pipeline) -> None:
        self._pipelines[name] = pipeline

    def get(self, name: str) -> Optional[Pipeline]:
        return self._pipelines.get(name)

    def run(self, name: str, ctx: PipelineContext) -> PipelineContext:
        pipeline = self._pipelines.get(name)
        if not pipeline:
            ctx.errors.append(f"Pipeline '{name}' not found")
            return ctx
        return pipeline.run(ctx)


pipeline_registry = PipelineRegistry()
