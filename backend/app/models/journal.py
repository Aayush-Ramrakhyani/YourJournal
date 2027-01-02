"""
Journal entry model (server-side mirror of the on-device entry).

Sync-aware design:
- `client_id`   : the UUID the device generated; the stable identity across devices.
- `updated_at`  : drives delta sync (last-writer-wins at the row level, with conflict
                  detection via `rev`).
- `rev`         : monotonically increasing per-entry revision; lets the client detect
                  when the server has a newer version than it pushed.
- `is_deleted`  : soft-delete tombstone so deletes propagate during sync.
"""
from __future__ import annotations

from sqlalchemy import BigInteger, Boolean, ForeignKey, Index, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base, TimestampMixin, UUIDMixin


class JournalEntry(UUIDMixin, TimestampMixin, Base):
    __tablename__ = "journal_entries"

    user_id: Mapped[str] = mapped_column(
        String(32), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
    )
    client_id: Mapped[str] = mapped_column(String(64), nullable=False, index=True)

    title: Mapped[str] = mapped_column(String(200), nullable=False)
    content: Mapped[str] = mapped_column(Text, nullable=False, default="")
    mood: Mapped[str] = mapped_column(String(20), nullable=False, default="neutral")

    # Epoch-millis (UTC) of the entry's calendar day — preserves original app semantics.
    entry_date_ms: Mapped[int] = mapped_column(BigInteger, nullable=False)
    day_bucket_ms: Mapped[int] = mapped_column(BigInteger, nullable=False, index=True)

    is_favorite: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    is_deleted: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False, index=True)
    rev: Mapped[int] = mapped_column(Integer, default=1, nullable=False)

    owner: Mapped["User"] = relationship(back_populates="entries")  # noqa: F821

    __table_args__ = (
        # One logical entry per (user, client_id); enables idempotent upserts.
        Index("uq_user_client", "user_id", "client_id", unique=True),
        Index("ix_user_updated", "user_id", "updated_at"),
    )
