import json
import random
import uuid
from typing import Any, Dict, List

from openai import AsyncOpenAI
from pydantic import ValidationError

from ..config import Settings
from ..errors import (
    InsufficientMaterialError,
    InvalidQuizOutputError,
    ModelUnavailableError,
    ProviderNotConfiguredError,
)
from ..schemas import (
    ChatRequest,
    ChatResponse,
    QuizGenerateRequest,
    QuizGenerateResponse,
    QuizModelOutput,
    QuizOption,
)

INSUFFICIENT_EVIDENCE_PHRASE = "当前课程资料没有提供足够依据"
MAX_CONTEXT_CHUNKS = 3
MAX_HISTORY_MESSAGES = 6
MAX_QUIZ_CONTEXT_CHUNKS = 5

SYSTEM_PROMPT = f"""你是 CourseMate 的课程复习助教。你只能依据用户消息中提供的“课程资料片段”回答学生问题。

必须遵守以下规则：
1. 主要依据必须是提供的课程资料片段，不得编造资料中没有的事实、公式、页码或来源。
2. 如果资料不足以回答问题，回答的第一句话必须明确写出“{INSUFFICIENT_EVIDENCE_PHRASE}”，然后简要说明缺少什么，不要猜测或补充资料之外的事实。
3. 可以使用类比或通俗解释帮助理解，但必须明确标注为“解释性说明”或“补充说明”，不得把这些解释说成资料原文。
4. 引用资料时只能引用片段中真实出现的材料名称和页码，不得虚构出处。
5. 使用简洁、清晰的中文回答，先说明资料内容，再在需要时给出解释性说明。
6. 输出纯文本，不要使用 Markdown 标记（例如 **、__、##、```）；需要分点时用“1.”或“-”开头即可。"""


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


QUIZ_SYSTEM_PROMPT = """你是 CourseMate 的课程练习出题助手。你只能依据用户消息中提供的“课程资料片段”出题。

必须遵守以下规则：
1. 只能考查资料片段中明确出现的概念、定义、规则或对比，不得引入片段中未出现的知识作为题目、选项或标准答案。
2. 只生成单选题；每题必须有 4 个选项（id 使用 A、B、C、D），且有且只有一个正确答案；correctOptionID 必须是 A、B、C、D 之一。
3. 每题必须包含 id、knowledgePoint、question、options、correctOptionID、explanation。knowledgePoint 使用简短的知识点名称；explanation 必须说明依据并引用资料内容，不得编造资料之外的事实或页码。
4. 严格按要求的题目数量出题；如果资料不足以支撑这些题目，不要编造题目，返回 {"insufficientContext": true}。
5. 正确答案的位置要分散，不要把所有题目的正确答案都放在 A。
6. 只输出一个 JSON 对象，不要输出 Markdown 代码块、解释或多余文字。JSON 结构：
{"questions": [{"id": "q1", "knowledgePoint": "...", "question": "...", "options": [{"id": "A", "text": "..."}, {"id": "B", "text": "..."}, {"id": "C", "text": "..."}, {"id": "D", "text": "..."}], "correctOptionID": "A", "explanation": "..."}]}"""


def build_quiz_messages(request: QuizGenerateRequest) -> List[Dict[str, str]]:
    chunks = request.context[:MAX_QUIZ_CONTEXT_CHUNKS]
    context_blocks = []
    for index, chunk in enumerate(chunks, start=1):
        context_blocks.append(
            f"[片段{index}] 材料：《{chunk.materialTitle}》第 {chunk.pageNumber} 页\n{chunk.text}"
        )
    context_text = "\n\n".join(context_blocks) if context_blocks else "（没有提供课程资料片段）"
    return [
        {"role": "system", "content": QUIZ_SYSTEM_PROMPT},
        {
            "role": "user",
            "content": (
                f"课程资料片段：\n{context_text}\n\n"
                f"出题要求：\n"
                f"- 知识点主题：{request.topic}\n"
                f"- 题目数量：{request.questionCount}\n"
                f"- 难度：{request.difficulty}\n"
                f"请只输出符合要求的 JSON。"
            ),
        },
    ]


def _strip_json_fence(content: str) -> str:
    text = content.strip()
    if text.startswith("```"):
        lines = text.splitlines()
        if lines and lines[0].strip().startswith("```"):
            lines = lines[1:]
        if lines and lines[-1].strip() == "```":
            lines = lines[:-1]
        text = "\n".join(lines).strip()
    return text


def parse_quiz_output(content: str, expected_count: int) -> QuizModelOutput:
    text = _strip_json_fence(content)
    if not text:
        raise InvalidQuizOutputError()
    try:
        payload: Any = json.loads(text)
    except Exception as exc:
        raise InvalidQuizOutputError() from exc
    if not isinstance(payload, dict):
        raise InvalidQuizOutputError()
    if payload.get("insufficientContext") is True:
        raise InsufficientMaterialError()
    try:
        output = QuizModelOutput.model_validate(payload)
    except ValidationError as exc:
        raise InvalidQuizOutputError() from exc
    if len(output.questions) != expected_count:
        raise InvalidQuizOutputError()
    return output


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

    async def generate_quiz(self, request: QuizGenerateRequest) -> QuizGenerateResponse:
        if not self._settings.provider_configured:
            raise ProviderNotConfiguredError()

        if not request.context:
            raise InsufficientMaterialError()

        client = AsyncOpenAI(
            api_key=self._settings.llm_api_key,
            base_url=self._settings.llm_base_url,
            timeout=30.0,
        )
        try:
            completion = await client.chat.completions.create(
                model=self._settings.llm_model,
                messages=build_quiz_messages(request),
                temperature=0.2,
            )
        except Exception as exc:
            raise ModelUnavailableError() from exc
        finally:
            try:
                await client.close()
            except Exception:
                pass

        content = ""
        try:
            raw_content: Any = completion.choices[0].message.content
            if isinstance(raw_content, str):
                content = raw_content
        except Exception as exc:
            raise ModelUnavailableError() from exc

        if not content.strip():
            raise ModelUnavailableError()

        output = _randomize_option_positions(parse_quiz_output(content, request.questionCount))
        return QuizGenerateResponse(
            id=f"quiz-{uuid.uuid4().hex[:12]}",
            topic=request.topic,
            questions=output.questions,
        )


def _randomize_option_positions(output: QuizModelOutput) -> QuizModelOutput:
    """模型倾向于把正确答案放在 A，打乱展示顺序以避免题目看起来像固定题库。"""
    rng = random.Random()
    for question in output.questions:
        options = list(question.options)
        correct_index = next(
            (index for index, option in enumerate(options) if option.id == question.correctOptionID),
            None,
        )
        if correct_index is None:
            continue
        order = list(range(len(options)))
        rng.shuffle(order)
        relabeled = [
            QuizOption(id=chr(ord("A") + position), text=options[index].text)
            for position, index in enumerate(order)
        ]
        question.options = relabeled
        question.correctOptionID = relabeled[order.index(correct_index)].id
    return output
