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

import base64
from datetime import datetime, timezone

from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models.journal import JournalEntry
from app.repositories.journal_repo import JournalRepository
from app.schemas.journal import JournalOut
from app.schemas.sync import (
    SyncConflict,
    SyncEntry,
    SyncPullResponse,
    SyncPushResponse,
)
from app.services.errors import InvalidCursor

_PULL_LIMIT = 500


def _now_ms() -> int:
    return int(datetime.now(timezone.utc).timestamp() * 1000)


def _encode_cursor(entry: JournalEntry) -> str:
    dt = entry.updated_at
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    raw = f"{dt.astimezone(timezone.utc).isoformat()}|{entry.id}"
    return base64.urlsafe_b64encode(raw.encode("utf-8")).decode("ascii")


def _decode_cursor(cursor: str) -> tuple[datetime, str]:
    try:
        raw = base64.urlsafe_b64decode(cursor.encode("ascii")).decode("utf-8")
        ts_str, entry_id = raw.split("|", 1)
        dt = datetime.fromisoformat(ts_str)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        if not entry_id or len(entry_id) > 64:
            raise ValueError("invalid entry id")
        return dt.astimezone(timezone.utc), entry_id
    except Exception as exc:
        raise InvalidCursor("Invalid sync cursor.") from exc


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
                try:
                    with self.db.begin_nested():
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
                except IntegrityError:
                    # Concurrent push inserted the same (user_id, client_id); resolve via conflict/update path.
                    existing = self.repo.get_by_client_id(user_id, item.client_id)
                    if existing is None:
                        raise

            # Conflict: server has a strictly newer revision than the client knew about.
            if existing.rev > item.rev:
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

        return SyncPushResponse(
            applied=[JournalOut.model_validate(e) for e in applied],
            conflicts=conflicts,
            server_time_ms=_now_ms(),
        )

    def pull(
        self,
        user_id: str,
        since_ms: int,
        *,
        cursor: str | None = None,
        limit: int | None = None,
    ) -> SyncPullResponse:
        page_limit = _PULL_LIMIT if limit is None else limit
        after = _decode_cursor(cursor) if cursor is not None else None
        rows = self.repo.changed_since(user_id, since_ms, limit=page_limit + 1, after=after)
        has_more = len(rows) > page_limit
        rows = rows[:page_limit]
        next_cursor = _encode_cursor(rows[-1]) if has_more and rows else None

        return SyncPullResponse(
            entries=[JournalOut.model_validate(e) for e in rows],
            server_time_ms=_now_ms(),
            has_more=has_more,
            next_cursor=next_cursor,
        )
