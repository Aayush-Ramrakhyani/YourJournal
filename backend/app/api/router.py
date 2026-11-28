"""Aggregates all v1 routers under the API prefix."""
from __future__ import annotations

from fastapi import APIRouter

from app.api.routes import account, attachments, auth, health, journals, sync

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(auth.router)
api_router.include_router(journals.router)
api_router.include_router(sync.router)
api_router.include_router(account.router)
api_router.include_router(attachments.router)
