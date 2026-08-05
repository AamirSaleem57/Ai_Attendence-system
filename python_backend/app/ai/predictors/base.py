from abc import ABC, abstractmethod
from dataclasses import dataclass
from typing import Any, Dict, List, Optional


@dataclass
class PredictionResult:
    """Standardised prediction output."""
    student_id: int
    prediction_type: str  # "performance", "attendance", "dropout"
    score: float          # 0.0 – 1.0
    risk_level: str       # "low", "medium", "high"
    details: Dict         # feature contributions, confidence intervals
    model_version: str


class BasePredictor(ABC):
    """Interface for AI prediction models."""

    name: str = "base_predictor"
    model_version: str = "1.0.0"

    @abstractmethod
    async def train(self, training_data: Any) -> Dict:
        """Train or update the model. Returns training metrics."""

    @abstractmethod
    async def predict(self, features: Dict) -> PredictionResult:
        """Run inference on a single student's features."""

    @abstractmethod
    async def predict_batch(self, features_list: List[Dict]) -> List[PredictionResult]:
        """Run inference on multiple students."""

    @abstractmethod
    async def get_feature_importance(self) -> Dict[str, float]:
        """Return feature names and their importance scores."""


class PredictorRegistry:
    """Holds all registered prediction models."""

    def __init__(self):
        self._predictors: Dict[str, BasePredictor] = {}

    def register(self, predictor: BasePredictor) -> None:
        self._predictors[predictor.name] = predictor

    def get(self, name: str) -> Optional[BasePredictor]:
        return self._predictors.get(name)

    def list(self) -> List[str]:
        return list(self._predictors.keys())


predictor_registry = PredictorRegistry()
