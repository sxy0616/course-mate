from typing import Any, Dict, List

from openai import AsyncOpenAI

from ..config import Settings
from ..errors import ModelUnavailableError, ProviderNotConfiguredError
from ..schemas import ChatRequest, ChatResponse

INSUFFICIENT_EVIDENCE_PHRASE = "当前课程资料没有提供足够依据"
MAX_CONTEXT_CHUNKS = 3
MAX_HISTORY_MESSAGES = 6

SYSTEM_PROMPT = f"""你是 CourseMate 的课程复习助教。你只能依据用户消息中提供的“课程资料片段”回答学生问题。

必须遵守以下规则：
1. 主要依据必须是提供的课程资料片段，不得编造资料中没有的事实、公式、页码或来源。
2. 如果资料不足以回答问题，回答的第一句话必须明确写出“{INSUFFICIENT_EVIDENCE_PHRASE}”，然后简要说明缺少什么，不要猜测或补充资料之外的事实。
3. 可以使用类比或通俗解释帮助理解，但必须明确标注为“解释性说明”或“补充说明”，不得把这些解释说成资料原文。
4. 引用资料时只能引用片段中真实出现的材料名称和页码，不得虚构出处。
5. 使用简洁、清晰的中文回答，先说明资料内容，再在需要时给出解释性说明。"""


def build_messages(request: ChatRequest) -> List[Dict[str, str]]:
    chunks = request.context[:MAX_CONTEXT_CHUNKS]
    if chunks:
        context_blocks = []
        for index, chunk in enumerate(chunks, start=1):
            context_blocks.append(
                f"[片段{index}] 材料：《{chunk.materialTitle}》第 {chunk.pageNumber} 页\n{chunk.text}"
            )
        context_text = "\n\n".join(context_blocks)
    else:
        context_text = "（没有提供课程资料片段）"

    messages: List[Dict[str, str]] = [{"role": "system", "content": SYSTEM_PROMPT}]
    for item in request.history[-MAX_HISTORY_MESSAGES:]:
        content = item.content.strip()
        if content:
            messages.append({"role": item.role, "content": content})
    messages.append(
        {
            "role": "user",
            "content": f"课程资料片段：\n{context_text}\n\n学生问题：{request.question}",
        }
    )
    return messages


def is_insufficient_evidence(answer: str) -> bool:
    head = answer.strip()[:120]
    return (
        INSUFFICIENT_EVIDENCE_PHRASE in head
        or "资料没有提供足够依据" in head
    )


class LLMService:
    def __init__(self, settings: Settings) -> None:
        self._settings = settings

    async def answer(self, request: ChatRequest) -> ChatResponse:
        if not self._settings.provider_configured:
            raise ProviderNotConfiguredError()

        if not request.context:
            return ChatResponse(
                answer=f"{INSUFFICIENT_EVIDENCE_PHRASE}。请先导入相关课程资料，或换一个更具体的问题。",
                insufficientEvidence=True,
            )

        client = AsyncOpenAI(
            api_key=self._settings.llm_api_key,
            base_url=self._settings.llm_base_url,
            timeout=30.0,
        )
        try:
            completion = await client.chat.completions.create(
                model=self._settings.llm_model,
                messages=build_messages(request),
                temperature=0.2,
            )
        except Exception as exc:
            raise ModelUnavailableError() from exc
        finally:
            try:
                await client.close()
            except Exception:
                pass

        answer = ""
        try:
            content: Any = completion.choices[0].message.content
            if isinstance(content, str):
                answer = content.strip()
        except Exception as exc:
            raise ModelUnavailableError() from exc

        if not answer:
            raise ModelUnavailableError()

        return ChatResponse(
            answer=answer,
            insufficientEvidence=is_insufficient_evidence(answer),
        )
