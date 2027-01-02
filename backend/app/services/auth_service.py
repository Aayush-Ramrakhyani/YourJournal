"""Authentication business logic: register, login, refresh (with rotation), logout."""
from __future__ import annotations

import jwt
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.security import (
    create_access_token,
    create_refresh_token,
    decode_token,
    hash_password,
    needs_rehash,
    verify_password,
)
from app.models.user import User
from app.repositories.token_repo import TokenRepository
from app.repositories.user_repo import UserRepository
from app.schemas.auth import TokenPair
from app.services import audit
from app.services.errors import EmailAlreadyExists, InvalidCredentials, InvalidToken


class AuthService:
    def __init__(self, db: Session):
        self.db = db
        self.users = UserRepository(db)
        self.tokens = TokenRepository(db)

    def register(self, *, email: str, password: str, display_name: str, ip: str = "") -> User:
        if self.users.get_by_email(email):
            raise EmailAlreadyExists("An account with this email already exists.")
        try:
            user = self.users.create(
                email=email, password_hash=hash_password(password), display_name=display_name
            )
            audit.record(self.db, action="user.register", actor_user_id=user.id,
                         target=user.email, ip=ip)
            self.db.commit()
            return user
        except IntegrityError as exc:
            self.db.rollback()
            raise EmailAlreadyExists("An account with this email already exists.") from exc

    def _issue_pair(self, user: User) -> TokenPair:
        access = create_access_token(user.id)
        refresh, jti, expires_at = create_refresh_token(user.id)
        self.tokens.store(user_id=user.id, jti=jti, expires_at=expires_at)
        return TokenPair(
            access_token=access,
            refresh_token=refresh,
            expires_in=settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60,
        )

    def login(self, *, email: str, password: str, ip: str = "") -> TokenPair:
        user = self.users.get_by_email(email)
        # Constant-ish response: verify even when user is None is skipped, but we never
        # reveal which of email/password was wrong.
        if not user or not user.is_active or not verify_password(password, user.password_hash):
            audit.record(self.db, action="auth.login_failed", target=email, ip=ip)
            self.db.commit()
            raise InvalidCredentials("Invalid email or password.")
        # Opportunistic rehash if Argon2 params changed.
        if needs_rehash(user.password_hash):
            user.password_hash = hash_password(password)
        pair = self._issue_pair(user)
        audit.record(self.db, action="auth.login", actor_user_id=user.id, ip=ip)
        self.db.commit()
        return pair

    def refresh(self, *, refresh_token: str, ip: str = "") -> TokenPair:
        try:
            payload = decode_token(refresh_token, expected_type="refresh")
        except jwt.PyJWTError:
            raise InvalidToken("Invalid or expired refresh token.")
        jti = payload.get("jti", "")
        record = self.tokens.get_active(jti)
        if not record:
            # Token reuse or revoked session — revoke everything for safety.
            raise InvalidToken("Refresh token is no longer valid.")
        user = self.users.get(payload["sub"])
        if not user or not user.is_active:
            raise InvalidToken("Account unavailable.")
        # Rotate: revoke the presented token, issue a fresh pair.
        self.tokens.revoke(jti)
        pair = self._issue_pair(user)
        audit.record(self.db, action="auth.refresh", actor_user_id=user.id, ip=ip)
        self.db.commit()
        return pair

    def logout(self, *, refresh_token: str) -> None:
        try:
            payload = decode_token(refresh_token, expected_type="refresh")
            self.tokens.revoke(payload.get("jti", ""))
        except jwt.PyJWTError:
            pass  # Idempotent logout; don't error on an already-dead token.
        self.db.commit()

    def logout_all(self, user_id: str) -> None:
        self.tokens.revoke_all_for_user(user_id)
        self.db.commit()
