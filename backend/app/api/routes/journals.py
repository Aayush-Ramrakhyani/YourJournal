"""Journal CRUD endpoints. Every route requires auth and enforces ownership."""
from __future__ import annotations

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.orm import Session

from app.core.deps import get_current_user
from app.db.session import get_db
from app.models.user import User
from app.schemas.journal import (
    JournalCreate,
    JournalOut,
    JournalPage,
    JournalUpdate,
    PageMeta,
)
from app.services.journal_service import JournalService

router = APIRouter(prefix="/journals", tags=["journals"])


@router.post("", response_model=JournalOut, status_code=status.HTTP_201_CREATED)
def create_entry(
    body: JournalCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return JournalService(db).create(user.id, body)


@router.get("", response_model=JournalPage)
def list_entries(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    q: str | None = Query(default=None, max_length=200),
    mood: str | None = Query(default=None, max_length=20),
    favorites_only: bool = False,
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
):
    items, total = JournalService(db).list(
        user.id, q=q, mood=mood, favorites_only=favorites_only, limit=limit, offset=offset
    )
    return JournalPage(
        items=[JournalOut.model_validate(i) for i in items],
        meta=PageMeta(total=total, limit=limit, offset=offset),
    )


@router.get("/{entry_id}", response_model=JournalOut)
def get_entry(
    entry_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    # IDOR-safe: service filters by (id, user_id); a foreign id yields 404.
    return JournalService(db).get(user.id, entry_id)


@router.patch("/{entry_id}", response_model=JournalOut)
def update_entry(
    entry_id: str,
    body: JournalUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return JournalService(db).update(user.id, entry_id, body)


@router.delete("/{entry_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_entry(
    entry_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    JournalService(db).delete(user.id, entry_id)
