from dataclasses import dataclass
import os

from dotenv import load_dotenv

load_dotenv()

_PLACEHOLDER_VALUES = {"", "replace_me", "your_api_key", "changeme"}


@dataclass(frozen=True)
class Settings:
    llm_base_url: str = ""
    llm_api_key: str = ""
    llm_model: str = ""

    @property
    def provider_configured(self) -> bool:
        base_url = self.llm_base_url.strip().lower()
        api_key = self.llm_api_key.strip().lower()
        model = self.llm_model.strip().lower()
        if base_url in _PLACEHOLDER_VALUES or "api.example.com" in base_url:
            return False
        if api_key in _PLACEHOLDER_VALUES or model in _PLACEHOLDER_VALUES:
            return False
        return True


def get_settings() -> Settings:
    return Settings(
        llm_base_url=os.getenv("LLM_BASE_URL", "").strip(),
        llm_api_key=os.getenv("LLM_API_KEY", "").strip(),
        llm_model=os.getenv("LLM_MODEL", "").strip(),
    )
