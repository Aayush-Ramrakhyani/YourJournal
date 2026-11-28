"""
Delta-sync engine.

Push: client sends a batch of entries (identified by client_id). For each:
  - new            -> insert
  - server older   -> update (server rev <= client rev)   => applied
  - server newer    -> CONFLICT (server rev > client rev)  => returned, NOT overwritten
This prevents silently clobbering a newer version written on another device.

Pull: client sends `since_ms`; server returns every row (including tombstones)
updated at/after that time so the client can reconcile locally.
"""
from __future__ import annotations

from datetime import datetime, timezone

from sqlalchemy.orm import Session

from app.models.journal import JournalEntry
from app.repositories.journal_repo import JournalRepository
from app.schemas.sync import (
    SyncConflict,
    SyncEntry,
    SyncPullResponse,
    SyncPushResponse,
)

_PULL_LIMIT = 500


def _now_ms() -> int:
    return int(datetime.now(timezone.utc).timestamp() * 1000)


class SyncService:
    def __init__(self, db: Session):
        self.db = db
        self.repo = JournalRepository(db)

    def push(self, user_id: str, entries: list[SyncEntry]) -> SyncPushResponse:
        applied: list[JournalEntry] = []
        conflicts: list[SyncConflict] = []

        for item in entries:
            existing = self.repo.get_by_client_id(user_id, item.client_id)
            if existing is None:
                entry = JournalEntry(
                    user_id=user_id,
                    client_id=item.client_id,
                    title=item.title,
                    content=item.content,
                    mood=item.mood.value,
                    entry_date_ms=item.entry_date_ms,
                    day_bucket_ms=item.day_bucket_ms,
                    is_favorite=item.is_favorite,
                    is_deleted=item.is_deleted,
                    rev=item.rev,
                )
                self.repo.add(entry)
                applied.append(entry)
                continue

            # Conflict: server has a strictly newer revision than the client knew about.
            if existing.rev > item.rev:
                from app.schemas.journal import JournalOut

                conflicts.append(
                    SyncConflict(
                        client_id=item.client_id,
                        reason="server_newer",
                        server=JournalOut.model_validate(existing),
                    )
                )
                continue

            existing.title = item.title
            existing.content = item.content
            existing.mood = item.mood.value
            existing.entry_date_ms = item.entry_date_ms
            existing.day_bucket_ms = item.day_bucket_ms
            existing.is_favorite = item.is_favorite
            existing.is_deleted = item.is_deleted
            existing.rev = max(existing.rev, item.rev) + 1
            applied.append(existing)

        self.db.commit()
        from app.schemas.journal import JournalOut

        return SyncPushResponse(
            applied=[JournalOut.model_validate(e) for e in applied],
            conflicts=conflicts,
            server_time_ms=_now_ms(),
        )

    def pull(self, user_id: str, since_ms: int) -> SyncPullResponse:
        rows = self.repo.changed_since(user_id, since_ms, limit=_PULL_LIMIT + 1)
        has_more = len(rows) > _PULL_LIMIT
        rows = rows[:_PULL_LIMIT]
        from app.schemas.journal import JournalOut

        return SyncPullResponse(
            entries=[JournalOut.model_validate(e) for e in rows],
            server_time_ms=_now_ms(),
            has_more=has_more,
        )
