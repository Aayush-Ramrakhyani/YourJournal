"""Data access for refresh tokens (revocable session store)."""
from __future__ import annotations

import hashlib
from datetime import datetime

from sqlalchemy import select, update
from sqlalchemy.orm import Session

from app.models.refresh_token import RefreshToken


def hash_jti(jti: str) -> str:
    return hashlib.sha256(jti.encode()).hexdigest()


class TokenRepository:
    def __init__(self, db: Session):
        self.db = db

    def store(self, *, user_id: str, jti: str, expires_at: datetime) -> RefreshToken:
        rec = RefreshToken(user_id=user_id, jti_hash=hash_jti(jti), expires_at=expires_at)
        self.db.add(rec)
        self.db.flush()
        return rec

    def get_active(self, jti: str) -> RefreshToken | None:
        stmt = select(RefreshToken).where(
            RefreshToken.jti_hash == hash_jti(jti),
            RefreshToken.revoked.is_(False),
        )
        return self.db.execute(stmt).scalar_one_or_none()

    def revoke(self, jti: str) -> None:
        self.db.execute(
            update(RefreshToken)
            .where(RefreshToken.jti_hash == hash_jti(jti))
            .values(revoked=True)
        )

    def revoke_all_for_user(self, user_id: str) -> None:
        self.db.execute(
            update(RefreshToken)
            .where(RefreshToken.user_id == user_id, RefreshToken.revoked.is_(False))
            .values(revoked=True)
        )
