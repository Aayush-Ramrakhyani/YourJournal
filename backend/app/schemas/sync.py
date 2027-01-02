"""Delta-sync schemas (push local changes, pull server changes)."""
from __future__ import annotations

from pydantic import BaseModel, Field

from app.schemas.journal import JournalCreate, JournalOut


class SyncEntry(JournalCreate):
    """A full entry the client wants to upsert, plus its delete tombstone + revision."""
    is_deleted: bool = False
    # Client's last-known revision; used for optimistic conflict detection.
    rev: int = Field(default=1, ge=1)


class SyncPushRequest(BaseModel):
    entries: list[SyncEntry] = Field(default_factory=list, max_length=500)


class SyncConflict(BaseModel):
    client_id: str
    reason: str
    server: JournalOut


class SyncPushResponse(BaseModel):
    applied: list[JournalOut]
    conflicts: list[SyncConflict]
    server_time_ms: int


class SyncPullResponse(BaseModel):
    entries: list[JournalOut]
    server_time_ms: int
    has_more: bool
    next_cursor: str | None = None
