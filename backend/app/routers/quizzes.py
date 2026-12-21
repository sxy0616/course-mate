from fastapi import APIRouter, Depends

from ..dependencies import get_llm_service
from ..schemas import QuizGenerateRequest, QuizGenerateResponse
from ..services.llm_service import LLMService

router = APIRouter(prefix="/api/v1", tags=["quizzes"])


@router.post("/quizzes/generate", response_model=QuizGenerateResponse)
async def generate_quiz(
    payload: QuizGenerateRequest,
    service: LLMService = Depends(get_llm_service),
) -> QuizGenerateResponse:
    return await service.generate_quiz(payload)
