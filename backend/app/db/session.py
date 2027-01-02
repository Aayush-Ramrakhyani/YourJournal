"""Database engine & session management."""
from __future__ import annotations

from collections.abc import Generator

from sqlalchemy import create_engine, event, text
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


def set_rls_user(db: Session, user_id: str) -> None:
    """Bind the authenticated user id for PostgreSQL Row-Level Security (transaction-local).

    Stores the id on ``db.info`` so any subsequent transactions on the same session
    (e.g., post-commit ORM attribute refreshes) also re-apply ``app.current_user_id``.
    """
    db.info["rls_user_id"] = user_id
    if db.in_transaction():
        bind = db.get_bind()
        if bind is not None and bind.dialect.name == "postgresql":
            db.execute(
                text("SELECT set_config('app.current_user_id', :uid, true)"),
                {"uid": user_id},
            )


@event.listens_for(Session, "after_begin")
def _apply_rls_on_begin(session: Session, _transaction, connection) -> None:
    uid = session.info.get("rls_user_id")
    if uid and connection.dialect.name == "postgresql":
        connection.execute(
            text("SELECT set_config('app.current_user_id', :uid, true)"),
            {"uid": uid},
        )


def get_db() -> Generator[Session, None, None]:
    """FastAPI dependency: a scoped DB session with guaranteed close."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.info.pop("rls_user_id", None)
        db.close()
