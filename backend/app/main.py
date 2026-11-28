"""
FastAPI application factory.

Wires middleware (CORS, security headers, rate limiting), routers, and global exception
handlers that return safe JSON (no stack traces / internal detail in production).
"""
from __future__ import annotations

import logging

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from slowapi import _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from slowapi.middleware import SlowAPIMiddleware

from app.api.router import api_router
from app.core.config import settings
from app.core.logging import configure_logging
from app.core.rate_limit import limiter
from app.middleware.security_headers import SecurityHeadersMiddleware
from app.services.errors import DomainError

log = logging.getLogger("yourjournal")


def create_app() -> FastAPI:
    configure_logging()

    app = FastAPI(
        title=settings.PROJECT_NAME,
        version="1.0.0",
        # Hide interactive docs in production to reduce surface area.
        docs_url=None if settings.is_production else "/docs",
        redoc_url=None if settings.is_production else "/redoc",
        openapi_url=None if settings.is_production else "/openapi.json",
    )

    # Rate limiting.
    app.state.limiter = limiter
    app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)
    app.add_middleware(SlowAPIMiddleware)

    # Security headers (outermost so they apply to every response).
    app.add_middleware(SecurityHeadersMiddleware)

    # CORS: only explicit trusted origins; never "*" with credentials.
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins_list,
        allow_credentials=True,
        allow_methods=["GET", "POST", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "X-Request-ID"],
        max_age=600,
    )

    # --- exception handlers: safe, uniform error shape ---
    @app.exception_handler(DomainError)
    async def _domain(_: Request, exc: DomainError):
        return JSONResponse(status_code=exc.status_code,
                            content={"error": exc.code, "detail": exc.message})

    @app.exception_handler(RequestValidationError)
    async def _validation(_: Request, exc: RequestValidationError):
        # Return which fields failed, but not internal tracebacks.
        return JSONResponse(status_code=422,
                            content={"error": "validation_error", "detail": exc.errors()})

    @app.exception_handler(Exception)
    async def _unhandled(request: Request, exc: Exception):
        log.exception("Unhandled error on %s %s", request.method, request.url.path)
        body = {"error": "internal_error", "detail": "An unexpected error occurred."}
        if settings.is_debug:  # dev only
            body["debug"] = repr(exc)
        return JSONResponse(status_code=500, content=body)

    app.include_router(api_router, prefix=settings.API_V1_PREFIX)
    return app


app = create_app()
