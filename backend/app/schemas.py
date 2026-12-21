from typing import List, Literal

from pydantic import BaseModel, Field, field_validator


class ContextChunk(BaseModel):
    chunkID: str
    materialTitle: str
    pageNumber: int = Field(ge=1)
    text: str


class HistoryMessage(BaseModel):
    role: Literal["user", "assistant"]
    content: str


class ChatRequest(BaseModel):
    question: str = Field(min_length=1)
    context: List[ContextChunk] = Field(default_factory=list)
    history: List[HistoryMessage] = Field(default_factory=list)

    @field_validator("question")
    @classmethod
    def validate_question(cls, value: str) -> str:
        trimmed = value.strip()
        if not trimmed:
            raise ValueError("问题不能为空")
        return trimmed


class ChatResponse(BaseModel):
    answer: str
    insufficientEvidence: bool = False


class HealthResponse(BaseModel):
    status: str = "ok"
    providerConfigured: bool
