from fastapi import APIRouter, Depends

from ..dependencies import get_llm_service
from ..schemas import ChatRequest, ChatResponse
from ..services.llm_service import LLMService

router = APIRouter(prefix="/api/v1", tags=["chat"])


@router.post("/chat", response_model=ChatResponse)
async def chat(
    payload: ChatRequest,
    service: LLMService = Depends(get_llm_service),
) -> ChatResponse:
    return await service.answer(payload)
