"""
Data access for journal entries.

Every method takes `user_id` and filters on it — ownership is enforced at the data layer
so no route can accidentally read/modify another user's entry (defence against IDOR,
in addition to PostgreSQL RLS in production).
"""
from __future__ import annotations

from datetime import datetime, timezone

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models.journal import JournalEntry


class JournalRepository:
    def __init__(self, db: Session):
        self.db = db

    def get_owned(self, user_id: str, entry_id: str) -> JournalEntry | None:
        stmt = select(JournalEntry).where(
            JournalEntry.id == entry_id, JournalEntry.user_id == user_id
        )
        return self.db.execute(stmt).scalar_one_or_none()

    def get_by_client_id(self, user_id: str, client_id: str) -> JournalEntry | None:
        stmt = select(JournalEntry).where(
            JournalEntry.user_id == user_id, JournalEntry.client_id == client_id
        )
        return self.db.execute(stmt).scalar_one_or_none()

    def list(
        self,
        user_id: str,
        *,
        limit: int,
        offset: int,
        q: str | None = None,
        mood: str | None = None,
        favorites_only: bool = False,
        include_deleted: bool = False,
    ) -> tuple[list[JournalEntry], int]:
        conds = [JournalEntry.user_id == user_id]
        if not include_deleted:
            conds.append(JournalEntry.is_deleted.is_(False))
        if q:
            like = f"%{q.lower()}%"
            conds.append(
                func.lower(JournalEntry.title).like(like)
                | func.lower(JournalEntry.content).like(like)
            )
        if mood:
            conds.append(JournalEntry.mood == mood)
        if favorites_only:
            conds.append(JournalEntry.is_favorite.is_(True))

        total = self.db.execute(
            select(func.count()).select_from(JournalEntry).where(*conds)
        ).scalar_one()

        stmt = (
            select(JournalEntry)
            .where(*conds)
            .order_by(JournalEntry.day_bucket_ms.desc(), JournalEntry.created_at.desc())
            .limit(limit)
            .offset(offset)
        )
        items = list(self.db.execute(stmt).scalars().all())
        return items, total

    def changed_since(
        self,
        user_id: str,
        since_ms: int,
        *,
        limit: int,
        after: tuple[datetime, str] | None = None,
    ) -> list[JournalEntry]:
        """Rows (incl. tombstones) updated at/after `since_ms`, deterministically ordered."""
        since_dt = datetime.fromtimestamp(since_ms / 1000, tz=timezone.utc)
        conds = [JournalEntry.user_id == user_id, JournalEntry.updated_at >= since_dt]
        if after is not None:
            cursor_dt, cursor_id = after
            conds.append(
                (JournalEntry.updated_at > cursor_dt)
                | ((JournalEntry.updated_at == cursor_dt) & (JournalEntry.id > cursor_id))
            )
        stmt = (
            select(JournalEntry)
            .where(*conds)
            .order_by(JournalEntry.updated_at.asc(), JournalEntry.id.asc())
            .limit(limit)
        )
        return list(self.db.execute(stmt).scalars().all())

    def add(self, entry: JournalEntry) -> JournalEntry:
        self.db.add(entry)
        self.db.flush()
        return entry
