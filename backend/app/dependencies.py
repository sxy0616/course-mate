from .config import get_settings
from .services.llm_service import LLMService


def get_llm_service() -> LLMService:
    return LLMService(get_settings())
