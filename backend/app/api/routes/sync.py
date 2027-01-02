"""Delta-sync endpoints (auth required, per-user scoped)."""
from __future__ import annotations

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.core.deps import get_current_user
from app.db.session import get_db
from app.models.user import User
from app.schemas.sync import SyncPullResponse, SyncPushRequest, SyncPushResponse
from app.services.sync_service import SyncService

router = APIRouter(prefix="/sync", tags=["sync"])


@router.post("/push", response_model=SyncPushResponse)
def push(
    body: SyncPushRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return SyncService(db).push(user.id, body.entries)


@router.get("/pull", response_model=SyncPullResponse)
def pull(
    since_ms: int = Query(default=0, ge=0, le=32_503_680_000_000),
    cursor: str | None = Query(default=None, max_length=256),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return SyncService(db).pull(user.id, since_ms, cursor=cursor)
