"""Journal entry schemas."""
from __future__ import annotations

from datetime import datetime
from enum import Enum

from pydantic import BaseModel, ConfigDict, Field


_MAX_INT64 = (1 << 63) - 1


class Mood(str, Enum):
    neutral = "neutral"
    happy = "happy"
    veryHappy = "veryHappy"
    sad = "sad"
    angry = "angry"
    crying = "crying"


class JournalBase(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    content: str = Field(default="", max_length=50_000)
    mood: Mood = Mood.neutral
    entry_date_ms: int = Field(ge=0, le=_MAX_INT64)
    day_bucket_ms: int = Field(ge=0, le=_MAX_INT64)
    is_favorite: bool = False


class JournalCreate(JournalBase):
    # Device-generated stable id; enables idempotent create + offline sync.
    client_id: str = Field(min_length=8, max_length=64)


class JournalUpdate(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=200)
    content: str | None = Field(default=None, max_length=50_000)
    mood: Mood | None = None
    entry_date_ms: int | None = Field(default=None, ge=0, le=_MAX_INT64)
    day_bucket_ms: int | None = Field(default=None, ge=0, le=_MAX_INT64)
    is_favorite: bool | None = None


class JournalOut(JournalBase):
    model_config = ConfigDict(from_attributes=True)

    id: str
    client_id: str
    is_deleted: bool
    rev: int
    created_at: datetime
    updated_at: datetime


class PageMeta(BaseModel):
    total: int
    limit: int
    offset: int


class JournalPage(BaseModel):
    items: list[JournalOut]
    meta: PageMeta
