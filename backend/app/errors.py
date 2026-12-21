from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException


class ProviderNotConfiguredError(Exception):
    """LLM 配置缺失或仍为占位值。"""


class ModelUnavailableError(Exception):
    """模型调用失败或返回空内容。"""


class InsufficientMaterialError(Exception):
    """课程资料不足，无法生成练习题。"""


class InvalidQuizOutputError(Exception):
    """模型返回的练习题不符合 JSON 结构或数量要求。"""


def error_response(status_code: int, code: str, message: str) -> JSONResponse:
    return JSONResponse(
        status_code=status_code,
        content={"error": {"code": code, "message": message}},
    )


def register_exception_handlers(app: FastAPI) -> None:
    @app.exception_handler(ProviderNotConfiguredError)
    async def handle_provider_not_configured(_: Request, __: ProviderNotConfiguredError) -> JSONResponse:
        return error_response(
            503,
            "MODEL_NOT_CONFIGURED",
            "AI 服务尚未配置，请检查后端 .env 中的 LLM 配置。",
        )

    @app.exception_handler(ModelUnavailableError)
    async def handle_model_unavailable(_: Request, __: ModelUnavailableError) -> JSONResponse:
        return error_response(
            502,
            "MODEL_UNAVAILABLE",
            "AI 服务暂时不可用，请稍后重试。",
        )

    @app.exception_handler(InsufficientMaterialError)
    async def handle_insufficient_material(_: Request, __: InsufficientMaterialError) -> JSONResponse:
        return error_response(
            422,
            "INSUFFICIENT_MATERIAL",
            "当前课程资料没有提供足够依据，无法生成练习题。",
        )

    @app.exception_handler(InvalidQuizOutputError)
    async def handle_invalid_quiz_output(_: Request, __: InvalidQuizOutputError) -> JSONResponse:
        return error_response(
            502,
            "QUIZ_OUTPUT_INVALID",
            "AI 生成的练习题格式无效，请稍后重试。",
        )

    @app.exception_handler(RequestValidationError)
    async def handle_validation_error(_: Request, __: RequestValidationError) -> JSONResponse:
        return error_response(422, "INVALID_REQUEST", "请求参数无效。")

    @app.exception_handler(StarletteHTTPException)
    async def handle_http_exception(_: Request, exc: StarletteHTTPException) -> JSONResponse:
        if exc.status_code == 404:
            return error_response(404, "NOT_FOUND", "请求的资源不存在。")
        return error_response(exc.status_code, "HTTP_ERROR", "请求无法处理。")

    @app.exception_handler(Exception)
    async def handle_unexpected_error(_: Request, __: Exception) -> JSONResponse:
        return error_response(500, "INTERNAL_ERROR", "服务内部错误，请稍后重试。")
