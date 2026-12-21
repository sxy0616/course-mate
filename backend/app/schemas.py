from typing import List, Literal

from pydantic import BaseModel, Field, field_validator, model_validator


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


class QuizOption(BaseModel):
    id: str = Field(min_length=1)
    text: str = Field(min_length=1)

    @field_validator("id", "text")
    @classmethod
    def validate_non_empty(cls, value: str) -> str:
        trimmed = value.strip()
        if not trimmed:
            raise ValueError("选项字段不能为空")
        return trimmed


class QuizQuestion(BaseModel):
    id: str = Field(min_length=1)
    knowledgePoint: str = Field(min_length=1)
    question: str = Field(min_length=1)
    options: List[QuizOption]
    correctOptionID: str = Field(min_length=1)
    explanation: str = Field(min_length=1)

    @field_validator("id", "knowledgePoint", "question", "correctOptionID", "explanation")
    @classmethod
    def validate_non_empty(cls, value: str) -> str:
        trimmed = value.strip()
        if not trimmed:
            raise ValueError("题目字段不能为空")
        return trimmed

    @field_validator("options")
    @classmethod
    def validate_options(cls, value: List[QuizOption]) -> List[QuizOption]:
        if len(value) != 4:
            raise ValueError("每题必须有 4 个选项")
        ids = [option.id for option in value]
        if len(set(ids)) != len(ids):
            raise ValueError("选项 ID 不能重复")
        return value

    @model_validator(mode="after")
    def validate_correct_option(self) -> "QuizQuestion":
        if self.correctOptionID not in {option.id for option in self.options}:
            raise ValueError("correctOptionID 必须对应某个选项")
        return self


class QuizModelOutput(BaseModel):
    questions: List[QuizQuestion]

    @model_validator(mode="after")
    def validate_question_ids(self) -> "QuizModelOutput":
        if not self.questions:
            raise ValueError("题目列表不能为空")
        ids = [question.id for question in self.questions]
        if len(set(ids)) != len(ids):
            raise ValueError("题目 ID 不能重复")
        return self


class QuizGenerateRequest(BaseModel):
    topic: str = Field(min_length=1)
    questionCount: int = Field(default=3, ge=1, le=5)
    difficulty: Literal["easy", "normal", "hard"] = "normal"
    context: List[ContextChunk] = Field(default_factory=list)

    @field_validator("topic")
    @classmethod
    def validate_topic(cls, value: str) -> str:
        trimmed = value.strip()
        if not trimmed:
            raise ValueError("知识点主题不能为空")
        return trimmed


class QuizGenerateResponse(BaseModel):
    id: str = Field(min_length=1)
    topic: str = Field(min_length=1)
    questions: List[QuizQuestion]

    @model_validator(mode="after")
    def validate_question_ids(self) -> "QuizGenerateResponse":
        if not self.questions:
            raise ValueError("题目列表不能为空")
        ids = [question.id for question in self.questions]
        if len(set(ids)) != len(ids):
            raise ValueError("题目 ID 不能重复")
        return self
