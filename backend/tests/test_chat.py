from app.config import Settings
from app.dependencies import get_llm_service
from app.main import app
from app.schemas import ChatResponse
from app.services import llm_service as llm_service_module
from app.services.llm_service import LLMService


def make_payload(context=None):
    if context is None:
        context = [
            {
                "chunkID": "chunk-p3-c0",
                "materialTitle": "计算机网络示例讲义",
                "pageNumber": 3,
                "text": "慢启动阶段每个 ACK 使 cwnd 增加 1 个 MSS，每经过一个 RTT 大约翻倍。",
            }
        ]
    return {
        "question": "为什么 TCP 慢启动阶段的拥塞窗口会快速增长？",
        "context": context,
        "history": [
            {"role": "user", "content": "什么是拥塞窗口？"},
            {"role": "assistant", "content": "拥塞窗口反映网络可用容量。"},
        ],
    }


class RecordingLLMService:
    def __init__(self, response=None):
        self.response = response or ChatResponse(answer="慢启动阶段 cwnd 快速增长。", insufficientEvidence=False)
        self.received_request = None

    async def answer(self, request):
        self.received_request = request
        return self.response


def test_chat_returns_answer_from_service(client):
    service = RecordingLLMService()
    app.dependency_overrides[get_llm_service] = lambda: service

    response = client.post("/api/v1/chat", json=make_payload())

    assert response.status_code == 200
    assert response.json() == {
        "answer": "慢启动阶段 cwnd 快速增长。",
        "insufficientEvidence": False,
    }
    assert service.received_request is not None
    assert len(service.received_request.context) == 1
    assert service.received_request.context[0].pageNumber == 3
    assert len(service.received_request.history) == 2


def test_chat_missing_configuration_returns_503(client):
    app.dependency_overrides[get_llm_service] = lambda: LLMService(Settings())

    response = client.post("/api/v1/chat", json=make_payload())

    assert response.status_code == 503
    assert response.json() == {
        "error": {
            "code": "MODEL_NOT_CONFIGURED",
            "message": "AI 服务尚未配置，请检查后端 .env 中的 LLM 配置。",
        }
    }


def test_chat_model_failure_returns_502_without_leaking_details(client, monkeypatch):
    secret_key = "super-secret-test-key"

    class FailingCompletions:
        async def create(self, **kwargs):
            raise RuntimeError(f"upstream failed for key {secret_key}")

    class FailingChat:
        def __init__(self):
            self.completions = FailingCompletions()

    class FailingOpenAI:
        def __init__(self, **kwargs):
            self.chat = FailingChat()

        async def close(self):
            pass

    monkeypatch.setattr(llm_service_module, "AsyncOpenAI", FailingOpenAI)
    settings = Settings(
        llm_base_url="https://llm.test/v1",
        llm_api_key=secret_key,
        llm_model="test-model",
    )
    app.dependency_overrides[get_llm_service] = lambda: LLMService(settings)

    response = client.post("/api/v1/chat", json=make_payload())

    assert response.status_code == 502
    assert response.json() == {
        "error": {
            "code": "MODEL_UNAVAILABLE",
            "message": "AI 服务暂时不可用，请稍后重试。",
        }
    }
    assert secret_key not in response.text
    assert "RuntimeError" not in response.text
    assert "Traceback" not in response.text


def test_chat_without_context_returns_insufficient_without_model_call(client, monkeypatch):
    def fail_if_called(**kwargs):
        raise AssertionError("AsyncOpenAI should not be called without context")

    monkeypatch.setattr(llm_service_module, "AsyncOpenAI", fail_if_called)
    settings = Settings(
        llm_base_url="https://llm.test/v1",
        llm_api_key="test-key",
        llm_model="test-model",
    )
    app.dependency_overrides[get_llm_service] = lambda: LLMService(settings)

    response = client.post("/api/v1/chat", json=make_payload(context=[]))

    assert response.status_code == 200
    body = response.json()
    assert body["insufficientEvidence"] is True
    assert "当前课程资料没有提供足够依据" in body["answer"]


def test_chat_validation_error_uses_unified_envelope(client):
    response = client.post("/api/v1/chat", json={"question": "   ", "context": [], "history": []})

    assert response.status_code == 422
    body = response.json()
    assert set(body.keys()) == {"error"}
    assert body["error"]["code"] == "INVALID_REQUEST"
    assert body["error"]["message"] == "请求参数无效。"


def test_unknown_path_uses_unified_envelope(client):
    response = client.get("/does-not-exist")

    assert response.status_code == 404
    assert response.json()["error"]["code"] == "NOT_FOUND"
