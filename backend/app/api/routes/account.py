"""Account management: export (data portability) and secure deletion (right to erasure)."""
from __future__ import annotations

from fastapi import APIRouter, Depends, Request, status
from sqlalchemy.orm import Session

from app.core.deps import get_current_user
from app.core.uploads import purge_user_uploads
from app.db.session import get_db
from app.models.user import User
from app.repositories.journal_repo import JournalRepository
from app.repositories.user_repo import UserRepository
from app.schemas.journal import JournalOut
from app.services import audit

router = APIRouter(prefix="/account", tags=["account"])


@router.get("/export")
def export_data(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Full export of the caller's own data (JSON)."""
    items, _ = JournalRepository(db).list(
        user.id, limit=100_000, offset=0, include_deleted=True
    )
    return {
        "account": {
            "id": user.id,
            "email": user.email,
            "display_name": user.display_name,
            "created_at": user.created_at.isoformat(),
        },
        "entries": [JournalOut.model_validate(i).model_dump(mode="json") for i in items],
    }


@router.delete("", status_code=status.HTTP_204_NO_CONTENT)
def delete_account(
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Permanently delete the caller's account and all data (cascade)."""
    user_id = user.id
    audit.record(
        db, action="account.delete", actor_user_id=user_id,
        ip=request.client.host if request.client else "",
    )
    UserRepository(db).delete(user)
    db.commit()
    purge_user_uploads(user_id)
