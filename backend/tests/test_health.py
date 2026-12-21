from app.config import Settings, get_settings
from app.main import app


def test_health_reports_unconfigured_provider(client):
    app.dependency_overrides[get_settings] = lambda: Settings()

    response = client.get("/health")

    assert response.status_code == 200
    assert response.json() == {"status": "ok", "providerConfigured": False}


def test_health_reports_configured_provider(client):
    app.dependency_overrides[get_settings] = lambda: Settings(
        llm_base_url="http://127.0.0.1:11434/v1",
        llm_api_key="test-key",
        llm_model="test-model",
    )

    response = client.get("/health")

    assert response.status_code == 200
    assert response.json() == {"status": "ok", "providerConfigured": True}


def test_settings_reject_placeholder_values(monkeypatch):
    monkeypatch.setenv("LLM_BASE_URL", "https://api.example.com/v1")
    monkeypatch.setenv("LLM_API_KEY", "replace_me")
    monkeypatch.setenv("LLM_MODEL", "replace_me")

    settings = get_settings()

    assert settings.provider_configured is False
