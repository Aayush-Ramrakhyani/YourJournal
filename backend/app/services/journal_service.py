"""Journal CRUD business logic. Ownership enforced on every operation."""
from __future__ import annotations

from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models.journal import JournalEntry
from app.repositories.journal_repo import JournalRepository
from app.schemas.journal import JournalCreate, JournalUpdate
from app.services.errors import NotFound


class JournalService:
    def __init__(self, db: Session):
        self.db = db
        self.repo = JournalRepository(db)

    def create(self, user_id: str, data: JournalCreate) -> JournalEntry:
        # Idempotent on client_id: a retried create returns the existing entry.
        existing = self.repo.get_by_client_id(user_id, data.client_id)
        if existing and not existing.is_deleted:
            return existing
        if existing and existing.is_deleted:
            self._apply(existing, data.model_dump())
            existing.is_deleted = False
            existing.rev += 1
            self.db.commit()
            return existing
        entry = JournalEntry(
            user_id=user_id,
            client_id=data.client_id,
            title=data.title,
            content=data.content,
            mood=data.mood.value,
            entry_date_ms=data.entry_date_ms,
            day_bucket_ms=data.day_bucket_ms,
            is_favorite=data.is_favorite,
        )
        try:
            self.repo.add(entry)
            self.db.commit()
            return entry
        except IntegrityError:
            self.db.rollback()
            concurrent = self.repo.get_by_client_id(user_id, data.client_id)
            if concurrent is None:
                raise
            if not concurrent.is_deleted:
                return concurrent
            self._apply(concurrent, data.model_dump())
            concurrent.is_deleted = False
            concurrent.rev += 1
            self.db.commit()
            return concurrent

    def get(self, user_id: str, entry_id: str) -> JournalEntry:
        entry = self.repo.get_owned(user_id, entry_id)
        if not entry or entry.is_deleted:
            raise NotFound("Journal entry not found.")
        return entry

    def list(self, user_id: str, **kwargs) -> tuple[list[JournalEntry], int]:
        return self.repo.list(user_id, **kwargs)

    def update(self, user_id: str, entry_id: str, data: JournalUpdate) -> JournalEntry:
        entry = self.get(user_id, entry_id)
        changes = data.model_dump(exclude_unset=True)
        if "mood" in changes and changes["mood"] is not None:
            changes["mood"] = changes["mood"].value
        self._apply(entry, changes)
        entry.rev += 1
        self.db.commit()
        return entry

    def delete(self, user_id: str, entry_id: str) -> None:
        entry = self.get(user_id, entry_id)
        # Soft delete so the tombstone can propagate to other devices during sync.
        entry.is_deleted = True
        entry.rev += 1
        self.db.commit()

    @staticmethod
    def _apply(entry: JournalEntry, changes: dict) -> None:
        for field in ("title", "content", "mood", "entry_date_ms",
                      "day_bucket_ms", "is_favorite"):
            if field in changes and changes[field] is not None:
                setattr(entry, field, changes[field])
