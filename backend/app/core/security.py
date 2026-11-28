"""
Cryptographic primitives: password hashing (Argon2id) and JWT tokens.

- Passwords are hashed with Argon2id (memory-hard, resistant to GPU cracking).
- Access/refresh tokens are signed JWTs. Refresh tokens additionally carry a random
  `jti` so individual sessions can be revoked server-side (see RefreshToken model).
"""
from __future__ import annotations

import secrets
import uuid
from datetime import datetime, timedelta, timezone
from typing import Any

import jwt
from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerifyMismatchError

from app.core.config import settings

# Argon2id with sensible interactive parameters.
_ph = PasswordHasher(time_cost=3, memory_cost=64 * 1024, parallelism=2)

ACCESS = "access"
REFRESH = "refresh"


def hash_password(password: str) -> str:
    return _ph.hash(password)


def verify_password(password: str, hashed: str) -> bool:
    try:
        return _ph.verify(hashed, password)
    except (VerifyMismatchError, InvalidHashError, Exception):
        # Never leak *why* verification failed.
        return False


def needs_rehash(hashed: str) -> bool:
    try:
        return _ph.check_needs_rehash(hashed)
    except Exception:
        return False


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _encode(payload: dict[str, Any], expires: timedelta) -> str:
    to_encode = payload.copy()
    to_encode.update({"iat": _now(), "exp": _now() + expires})
    return jwt.encode(to_encode, settings.JWT_SECRET_KEY, algorithm=settings.JWT_ALGORITHM)


def create_access_token(user_id: str) -> str:
    return _encode({"sub": str(user_id), "type": ACCESS},
                   timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES))


def create_refresh_token(user_id: str) -> tuple[str, str, datetime]:
    """Returns (token, jti, expires_at). The jti is stored (hashed) for revocation."""
    jti = uuid.uuid4().hex
    expires_at = _now() + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)
    token = jwt.encode(
        {"sub": str(user_id), "type": REFRESH, "jti": jti,
         "iat": _now(), "exp": expires_at},
        settings.JWT_SECRET_KEY, algorithm=settings.JWT_ALGORITHM,
    )
    return token, jti, expires_at


def decode_token(token: str, expected_type: str | None = None) -> dict[str, Any]:
    """Decodes & validates a JWT. Raises jwt exceptions on failure."""
    payload = jwt.decode(token, settings.JWT_SECRET_KEY, algorithms=[settings.JWT_ALGORITHM])
    if expected_type and payload.get("type") != expected_type:
        raise jwt.InvalidTokenError("unexpected token type")
    return payload


def random_token(nbytes: int = 32) -> str:
    """URL-safe random token for signed-URL style references, etc."""
    return secrets.token_urlsafe(nbytes)
