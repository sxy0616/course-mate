from fastapi import FastAPI

from .errors import register_exception_handlers
from .routers import chat, health


def create_app() -> FastAPI:
    app = FastAPI(title="CourseMate AI Backend", version="1.0.0")
    register_exception_handlers(app)
    app.include_router(health.router)
    app.include_router(chat.router)
    return app


app = create_app()
