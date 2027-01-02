"""Shared FastAPI dependencies: current user resolution + admin guard."""
from __future__ import annotations

import jwt
from fastapi import Depends, Header, HTTPException, status
from sqlalchemy.orm import Session

from app.core.security import decode_token
from app.db.session import get_db, set_rls_user
from app.models.user import User
from app.repositories.user_repo import UserRepository

_UNAUTH = HTTPException(
    status_code=status.HTTP_401_UNAUTHORIZED,
    detail="Not authenticated",
    headers={"WWW-Authenticate": "Bearer"},
)


def get_current_user(
    authorization: str | None = Header(default=None),
    db: Session = Depends(get_db),
) -> User:
    if not authorization or not authorization.lower().startswith("bearer "):
        raise _UNAUTH
    token = authorization.split(" ", 1)[1].strip()
    try:
        payload = decode_token(token, expected_type="access")
    except jwt.PyJWTError:
        raise _UNAUTH
    user = UserRepository(db).get(payload.get("sub", ""))
    if not user or not user.is_active:
        raise _UNAUTH
    set_rls_user(db, user.id)
    return user


def require_admin(user: User = Depends(get_current_user)) -> User:
    # Authorization is enforced server-side; never trust a client-sent role.
    if not user.is_admin:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Admin only")
    return user
