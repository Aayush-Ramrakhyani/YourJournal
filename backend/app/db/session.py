"""Database engine & session management."""
from __future__ import annotations

from collections.abc import Generator

from sqlalchemy import create_engine, event
from sqlalchemy.orm import Session, sessionmaker

from app.core.config import settings

# SQLite (tests/local) needs check_same_thread off for the TestClient thread pool.
_connect_args = {"check_same_thread": False} if settings.is_sqlite else {}

engine = create_engine(
    settings.DATABASE_URL,
    connect_args=_connect_args,
    pool_pre_ping=True,
    future=True,
)

if settings.is_sqlite:
    # Enforce foreign keys on SQLite (off by default).
    @event.listens_for(engine, "connect")
    def _fk_pragma(dbapi_con, _):  # pragma: no cover - trivial
        dbapi_con.execute("PRAGMA foreign_keys=ON")


SessionLocal = sessionmaker(bind=engine, autoflush=False, autocommit=False, class_=Session)


def get_db() -> Generator[Session, None, None]:
    """FastAPI dependency: a scoped DB session with guaranteed close."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
