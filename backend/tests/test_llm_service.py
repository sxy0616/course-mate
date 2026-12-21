import asyncio
from types import SimpleNamespace

import pytest

from app.config import Settings
from app.errors import ModelUnavailableError, ProviderNotConfiguredError
from app.schemas import ChatRequest, ChatResponse, ContextChunk, HistoryMessage
from app.services import llm_service as llm_service_module
from app.services.llm_service import (
    INSUFFICIENT_EVIDENCE_PHRASE,
    LLMService,
    build_messages,
    is_insufficient_evidence,
)


def configured_settings():
    return Settings(
        llm_base_url="https://llm.test/v1",
        llm_api_key="test-key",
        llm_model="test-model",
    )


def make_request(context=None, history=None):
    if context is None:
        context = [
            ContextChunk(
                chunkID="chunk-p3-c0",
                materialTitle="计算机网络示例讲义",
                pageNumber=3,
                text="慢启动阶段每个 ACK 使 cwnd 增加 1 个 MSS，每经过一个 RTT 大约翻倍。",
            )
        ]
    if history is None:
        history = []
    return ChatRequest(question="为什么慢启动阶段 cwnd 增长快？", context=context, history=history)


def install_fake_openai(monkeypatch, *, content="基于资料的回答", error=None):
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


def test_build_messages_limits_context_to_three_and_history_to_six():
    context = [
        ContextChunk(
            chunkID=f"c{i}",
            materialTitle="资料",
            pageNumber=i,
            text=f"片段正文{i}",
        )
        for i in range(1, 6)
    ]
    history = [
        HistoryMessage(role="user" if i % 2 == 0 else "assistant", content=f"历史{i}")
        for i in range(1, 9)
    ]

    messages = build_messages(ChatRequest(question="测试问题", context=context, history=history))

    assert messages[0]["role"] == "system"
    assert INSUFFICIENT_EVIDENCE_PHRASE in messages[0]["content"]
    assert "不得编造" in messages[0]["content"]
    assert "解释性说明" in messages[0]["content"]

    history_messages = messages[1:-1]
    assert len(history_messages) == 6
    assert [item["content"] for item in history_messages] == [f"历史{i}" for i in range(3, 9)]

    final_message = messages[-1]
    assert final_message["role"] == "user"
    assert "测试问题" in final_message["content"]
    assert "片段正文1" in final_message["content"]
    assert "片段正文3" in final_message["content"]
    assert "片段正文4" not in final_message["content"]
    assert "片段正文5" not in final_message["content"]


def test_service_returns_answer_and_uses_configured_model(monkeypatch):
    recorded = install_fake_openai(monkeypatch, content="慢启动阶段 cwnd 快速增长。")

    response = asyncio.run(LLMService(configured_settings()).answer(make_request()))

    assert response == ChatResponse(answer="慢启动阶段 cwnd 快速增长。", insufficientEvidence=False)
    assert recorded["client_kwargs"]["api_key"] == "test-key"
    assert recorded["client_kwargs"]["base_url"] == "https://llm.test/v1"
    assert recorded["create_kwargs"]["model"] == "test-model"
    assert recorded["closed"] is True
    assert "慢启动" in recorded["create_kwargs"]["messages"][-1]["content"]


def test_service_flags_insufficient_evidence(monkeypatch):
    install_fake_openai(
        monkeypatch,
        content=f"{INSUFFICIENT_EVIDENCE_PHRASE}。片段中没有关于该算法的说明。",
    )

    response = asyncio.run(LLMService(configured_settings()).answer(make_request()))

    assert response.insufficientEvidence is True


def test_is_insufficient_evidence_detects_phrase():
    assert is_insufficient_evidence("当前课程资料没有提供足够依据。资料中没有相关内容。")
    assert not is_insufficient_evidence("根据资料，慢启动阶段 cwnd 每 RTT 大约翻倍。")


def test_service_raises_when_provider_not_configured(monkeypatch):
    def fail_if_called(**kwargs):
        raise AssertionError("AsyncOpenAI should not be called")

    monkeypatch.setattr(llm_service_module, "AsyncOpenAI", fail_if_called)

    with pytest.raises(ProviderNotConfiguredError):
        asyncio.run(LLMService(Settings()).answer(make_request()))


def test_service_wraps_upstream_failure(monkeypatch):
    recorded = install_fake_openai(monkeypatch, error=RuntimeError("upstream down"))

    with pytest.raises(ModelUnavailableError):
        asyncio.run(LLMService(configured_settings()).answer(make_request()))

    assert recorded.get("closed") is True


def test_service_returns_insufficient_without_context_and_skips_model(monkeypatch):
    def fail_if_called(**kwargs):
        raise AssertionError("AsyncOpenAI should not be called")

    monkeypatch.setattr(llm_service_module, "AsyncOpenAI", fail_if_called)

    response = asyncio.run(LLMService(configured_settings()).answer(make_request(context=[])))

    assert response.insufficientEvidence is True
    assert INSUFFICIENT_EVIDENCE_PHRASE in response.answer


@pytest.mark.parametrize("content", ["", "   ", None])
def test_service_raises_on_empty_answer(monkeypatch, content):
    install_fake_openai(monkeypatch, content=content)

    with pytest.raises(ModelUnavailableError):
        asyncio.run(LLMService(configured_settings()).answer(make_request()))
