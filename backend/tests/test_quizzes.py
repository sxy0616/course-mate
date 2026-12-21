from app.config import Settings
from app.dependencies import get_llm_service
from app.main import app
from app.schemas import QuizGenerateResponse, QuizOption, QuizQuestion
from app.services import llm_service as llm_service_module
from app.services.llm_service import LLMService


def make_question(index: int) -> QuizQuestion:
    return QuizQuestion(
        id=f"q{index}",
        knowledgePoint="Slow Start",
        question=f"题目 {index}",
        options=[
            QuizOption(id="A", text="选项 A"),
            QuizOption(id="B", text="选项 B"),
            QuizOption(id="C", text="选项 C"),
            QuizOption(id="D", text="选项 D"),
        ],
        correctOptionID="A",
        explanation="资料说明选项 A 正确。",
    )


def make_quiz_response(topic: str = "TCP Slow Start") -> QuizGenerateResponse:
    return QuizGenerateResponse(
        id="quiz-test-001",
        topic=topic,
        questions=[make_question(1), make_question(2), make_question(3)],
    )


def make_payload(context=None, questionCount=3, topic="TCP Slow Start"):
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
        "topic": topic,
        "questionCount": questionCount,
        "difficulty": "normal",
        "context": context,
    }


class RecordingQuizService:
    def __init__(self, response=None):
        self.response = response or make_quiz_response()
        self.received_request = None

    async def generate_quiz(self, request):
        self.received_request = request
        return self.response


class FailingQuizCompletions:
    def __init__(self, content=None, error=None):
        self.content = content
        self.error = error

    async def create(self, **kwargs):
        if self.error is not None:
            raise self.error
        from types import SimpleNamespace

        return SimpleNamespace(
            choices=[SimpleNamespace(message=SimpleNamespace(content=self.content))]
        )


def install_fake_openai(monkeypatch, *, content=None, error=None):
    class FakeChat:
        def __init__(self):
            self.completions = FailingQuizCompletions(content=content, error=error)

    class FakeOpenAI:
        def __init__(self, **kwargs):
            self.chat = FakeChat()

        async def close(self):
            pass

    monkeypatch.setattr(llm_service_module, "AsyncOpenAI", FakeOpenAI)


def test_generate_quiz_returns_questions_from_service(client):
    service = RecordingQuizService()
    app.dependency_overrides[get_llm_service] = lambda: service

    response = client.post("/api/v1/quizzes/generate", json=make_payload())

    assert response.status_code == 200
    body = response.json()
    assert body["id"] == "quiz-test-001"
    assert body["topic"] == "TCP Slow Start"
    assert len(body["questions"]) == 3
    assert body["questions"][0]["options"][0] == {"id": "A", "text": "选项 A"}
    assert service.received_request is not None
    assert service.received_request.topic == "TCP Slow Start"
    assert service.received_request.questionCount == 3
    assert service.received_request.difficulty == "normal"
    assert len(service.received_request.context) == 1


def test_generate_quiz_missing_configuration_returns_503(client):
    app.dependency_overrides[get_llm_service] = lambda: LLMService(Settings())

    response = client.post("/api/v1/quizzes/generate", json=make_payload())

    assert response.status_code == 503
    assert response.json()["error"]["code"] == "MODEL_NOT_CONFIGURED"


def test_generate_quiz_insufficient_context_returns_explicit_error(client, monkeypatch):
    def fail_if_called(**kwargs):
        raise AssertionError("AsyncOpenAI should not be called without context")

    monkeypatch.setattr(llm_service_module, "AsyncOpenAI", fail_if_called)
    settings = Settings(
        llm_base_url="https://llm.test/v1",
        llm_api_key="test-key",
        llm_model="test-model",
    )
    app.dependency_overrides[get_llm_service] = lambda: LLMService(settings)

    response = client.post("/api/v1/quizzes/generate", json=make_payload(context=[]))

    assert response.status_code == 422
    assert response.json() == {
        "error": {
            "code": "INSUFFICIENT_MATERIAL",
            "message": "当前课程资料没有提供足够依据，无法生成练习题。",
        }
    }


def test_generate_quiz_model_failure_returns_502_without_leaking_details(client, monkeypatch):
    secret_key = "super-secret-quiz-key"
    install_fake_openai(monkeypatch, error=RuntimeError(f"upstream failed for key {secret_key}"))
    settings = Settings(
        llm_base_url="https://llm.test/v1",
        llm_api_key=secret_key,
        llm_model="test-model",
    )
    app.dependency_overrides[get_llm_service] = lambda: LLMService(settings)

    response = client.post("/api/v1/quizzes/generate", json=make_payload())

    assert response.status_code == 502
    assert response.json() == {
        "error": {
            "code": "MODEL_UNAVAILABLE",
            "message": "AI 服务暂时不可用，请稍后重试。",
        }
    }
    assert secret_key not in response.text
    assert "RuntimeError" not in response.text


def test_generate_quiz_invalid_model_output_returns_502(client, monkeypatch):
    install_fake_openai(monkeypatch, content='{"questions": []}')
    settings = Settings(
        llm_base_url="https://llm.test/v1",
        llm_api_key="test-key",
        llm_model="test-model",
    )
    app.dependency_overrides[get_llm_service] = lambda: LLMService(settings)

    response = client.post("/api/v1/quizzes/generate", json=make_payload())

    assert response.status_code == 502
    assert response.json() == {
        "error": {
            "code": "QUIZ_OUTPUT_INVALID",
            "message": "AI 生成的练习题格式无效，请稍后重试。",
        }
    }


def test_generate_quiz_validation_error_uses_unified_envelope(client):
    response = client.post(
        "/api/v1/quizzes/generate",
        json=make_payload(topic="   ", questionCount=0),
    )

    assert response.status_code == 422
    body = response.json()
    assert set(body.keys()) == {"error"}
    assert body["error"]["code"] == "INVALID_REQUEST"
    assert body["error"]["message"] == "请求参数无效。"
