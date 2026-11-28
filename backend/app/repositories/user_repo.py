"""Data access for users. All queries are parameterized via the ORM (no string SQL)."""
from __future__ import annotations

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.user import User


class UserRepository:
    def __init__(self, db: Session):
        self.db = db

    def get(self, user_id: str) -> User | None:
        return self.db.get(User, user_id)

    def get_by_email(self, email: str) -> User | None:
        # Email stored/compared lowercase for case-insensitive uniqueness.
        stmt = select(User).where(User.email == email.lower())
        return self.db.execute(stmt).scalar_one_or_none()

    def create(self, *, email: str, password_hash: str, display_name: str) -> User:
        user = User(email=email.lower(), password_hash=password_hash,
                    display_name=display_name)
        self.db.add(user)
        self.db.flush()
        return user

    def delete(self, user: User) -> None:
        # Cascades to entries + refresh tokens (ORM relationship cascade + FK ondelete).
        self.db.delete(user)
