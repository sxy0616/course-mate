import asyncio
import json
from types import SimpleNamespace

import pytest

from app.config import Settings
from app.errors import (
    InsufficientMaterialError,
    InvalidQuizOutputError,
    ModelUnavailableError,
    ProviderNotConfiguredError,
)
from app.schemas import ContextChunk, QuizGenerateRequest
from app.services import llm_service as llm_service_module
from app.services.llm_service import (
    LLMService,
    build_quiz_messages,
    parse_quiz_output,
)


def configured_settings():
    return Settings(
        llm_base_url="https://llm.test/v1",
        llm_api_key="test-key",
        llm_model="test-model",
    )


def make_context(count=1):
    return [
        ContextChunk(
            chunkID=f"chunk-{i}",
            materialTitle=f"资料{i}",
            pageNumber=i,
            text=f"课程资料正文{i}：慢启动阶段 cwnd 每 RTT 约翻倍。",
        )
        for i in range(1, count + 1)
    ]


def make_quiz_request(context=None, question_count=3, topic="TCP Slow Start"):
    if context is None:
        context = make_context()
    return QuizGenerateRequest(
        topic=topic,
        questionCount=question_count,
        difficulty="normal",
        context=context,
    )


def valid_quiz_payload(count=3):
    return {
        "questions": [
            {
                "id": f"q{i}",
                "knowledgePoint": "Slow Start",
                "question": f"关于慢启动的说法，哪项正确？（{i}）",
                "options": [
                    {"id": "A", "text": "cwnd 每 RTT 约翻倍"},
                    {"id": "B", "text": "cwnd 保持不变"},
                    {"id": "C", "text": "cwnd 立即减半"},
                    {"id": "D", "text": "cwnd 设为 0"},
                ],
                "correctOptionID": "A",
                "explanation": "资料说明慢启动阶段 cwnd 每经过一个 RTT 约翻倍。",
            }
            for i in range(1, count + 1)
        ]
    }


def install_fake_openai(monkeypatch, *, content=None, error=None):
    recorded = {}

    class FakeCompletions:
        async def create(self, **kwargs):
            recorded["create_kwargs"] = kwargs
            if error is not None:
                raise error
            return SimpleNamespace(
                choices=[SimpleNamespace(message=SimpleNamespace(content=content))]
            )

    class FakeChat:
        def __init__(self):
            self.completions = FakeCompletions()

    class FakeOpenAI:
        def __init__(self, **kwargs):
            recorded["client_kwargs"] = kwargs
            self.chat = FakeChat()

        async def close(self):
            recorded["closed"] = True

    monkeypatch.setattr(llm_service_module, "AsyncOpenAI", FakeOpenAI)
    return recorded


def test_build_quiz_messages_limits_context_and_includes_requirements():
    request = make_quiz_request(context=make_context(7), question_count=3, topic="Flow Control")

    messages = build_quiz_messages(request)

    assert messages[0]["role"] == "system"
    assert "只能依据" in messages[0]["content"]
    assert "4 个选项" in messages[0]["content"]
    assert "insufficientContext" in messages[0]["content"]

    user_content = messages[-1]["content"]
    assert "Flow Control" in user_content
    assert "题目数量：3" in user_content
    assert "normal" in user_content
    assert "课程资料正文1" in user_content
    assert "课程资料正文5" in user_content
    assert "课程资料正文6" not in user_content
    assert "课程资料正文7" not in user_content


def test_parse_quiz_output_accepts_plain_and_fenced_json():
    payload = json.dumps(valid_quiz_payload(), ensure_ascii=False)

    plain = parse_quiz_output(payload, 3)
    fenced = parse_quiz_output(f"```json\n{payload}\n```", 3)

    assert len(plain.questions) == 3
    assert len(fenced.questions) == 3
    assert plain.questions[0].correctOptionID == "A"
    assert len(plain.questions[0].options) == 4


def test_parse_quiz_output_detects_insufficient_context():
    with pytest.raises(InsufficientMaterialError):
        parse_quiz_output('{"insufficientContext": true, "reason": "资料不足"}', 3)


def test_parse_quiz_output_rejects_invalid_json_and_non_object():
    with pytest.raises(InvalidQuizOutputError):
        parse_quiz_output("这不是 JSON", 3)
    with pytest.raises(InvalidQuizOutputError):
        parse_quiz_output("[]", 3)
    with pytest.raises(InvalidQuizOutputError):
        parse_quiz_output("", 3)


def test_parse_quiz_output_rejects_wrong_question_count():
    with pytest.raises(InvalidQuizOutputError):
        parse_quiz_output(json.dumps(valid_quiz_payload(2), ensure_ascii=False), 3)


def test_parse_quiz_output_rejects_invalid_options():
    payload = valid_quiz_payload()
    payload["questions"][0]["options"] = payload["questions"][0]["options"][:3]
    with pytest.raises(InvalidQuizOutputError):
        parse_quiz_output(json.dumps(payload, ensure_ascii=False), 3)


def test_parse_quiz_output_rejects_duplicate_option_ids():
    payload = valid_quiz_payload()
    payload["questions"][0]["options"][1]["id"] = "A"
    with pytest.raises(InvalidQuizOutputError):
        parse_quiz_output(json.dumps(payload, ensure_ascii=False), 3)


def test_parse_quiz_output_rejects_unknown_correct_option():
    payload = valid_quiz_payload()
    payload["questions"][0]["correctOptionID"] = "E"
    with pytest.raises(InvalidQuizOutputError):
        parse_quiz_output(json.dumps(payload, ensure_ascii=False), 3)


def test_parse_quiz_output_rejects_duplicate_question_ids_and_missing_fields():
    duplicate = valid_quiz_payload()
    duplicate["questions"][1]["id"] = "q1"
    with pytest.raises(InvalidQuizOutputError):
        parse_quiz_output(json.dumps(duplicate, ensure_ascii=False), 3)

    missing = valid_quiz_payload()
    del missing["questions"][0]["explanation"]
    with pytest.raises(InvalidQuizOutputError):
        parse_quiz_output(json.dumps(missing, ensure_ascii=False), 3)


def test_generate_quiz_success_uses_configured_model(monkeypatch):
    content = json.dumps(valid_quiz_payload(), ensure_ascii=False)
    recorded = install_fake_openai(monkeypatch, content=content)

    response = asyncio.run(LLMService(configured_settings()).generate_quiz(make_quiz_request()))

    assert response.topic == "TCP Slow Start"
    assert response.id.startswith("quiz-")
    assert len(response.questions) == 3
    assert recorded["client_kwargs"]["api_key"] == "test-key"
    assert recorded["client_kwargs"]["base_url"] == "https://llm.test/v1"
    assert recorded["create_kwargs"]["model"] == "test-model"
    assert recorded["closed"] is True
    assert "TCP Slow Start" in recorded["create_kwargs"]["messages"][-1]["content"]


def test_generate_quiz_raises_when_provider_not_configured(monkeypatch):
    def fail_if_called(**kwargs):
        raise AssertionError("AsyncOpenAI should not be called")

    monkeypatch.setattr(llm_service_module, "AsyncOpenAI", fail_if_called)

    with pytest.raises(ProviderNotConfiguredError):
        asyncio.run(LLMService(Settings()).generate_quiz(make_quiz_request()))


def test_generate_quiz_raises_without_context_and_skips_model(monkeypatch):
    def fail_if_called(**kwargs):
        raise AssertionError("AsyncOpenAI should not be called")

    monkeypatch.setattr(llm_service_module, "AsyncOpenAI", fail_if_called)

    with pytest.raises(InsufficientMaterialError):
        asyncio.run(
            LLMService(configured_settings()).generate_quiz(make_quiz_request(context=[]))
        )


def test_generate_quiz_wraps_upstream_failure(monkeypatch):
    recorded = install_fake_openai(monkeypatch, error=RuntimeError("upstream down"))

    with pytest.raises(ModelUnavailableError):
        asyncio.run(LLMService(configured_settings()).generate_quiz(make_quiz_request()))

    assert recorded.get("closed") is True


@pytest.mark.parametrize("content", ["", "   ", None])
def test_generate_quiz_raises_on_empty_model_content(monkeypatch, content):
    install_fake_openai(monkeypatch, content=content)

    with pytest.raises(ModelUnavailableError):
        asyncio.run(LLMService(configured_settings()).generate_quiz(make_quiz_request()))


def test_generate_quiz_raises_on_invalid_model_output(monkeypatch):
    install_fake_openai(monkeypatch, content='{"questions": []}')

    with pytest.raises(InvalidQuizOutputError):
        asyncio.run(LLMService(configured_settings()).generate_quiz(make_quiz_request()))
