"""Authentication endpoints. Public forms are rate-limited to resist abuse/brute-force.

NOTE: this module intentionally does NOT use `from __future__ import annotations`.
slowapi's `@limiter.limit` wrapper carries slowapi's module globals, so stringized
(PEP 563) annotations on decorated routes can't be resolved by FastAPI, which would
make it treat the request body as a query param. Keeping real annotations avoids that.
"""
from typing import Optional

from fastapi import APIRouter, Depends, Request, status
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.deps import get_current_user
from app.core.rate_limit import limiter
from app.db.session import get_db
from app.models.user import User
from app.schemas.auth import LoginRequest, RefreshRequest, RegisterRequest, TokenPair
from app.schemas.user import UserOut
from app.services.auth_service import AuthService

router = APIRouter(prefix="/auth", tags=["auth"])


def _ip(request: Request) -> str:
    return request.client.host if request.client else ""


@router.post("/register", response_model=UserOut, status_code=status.HTTP_201_CREATED)
@limiter.limit(settings.REGISTER_RATE_LIMIT)
def register(request: Request, body: RegisterRequest, db: Session = Depends(get_db)):
    user = AuthService(db).register(
        email=body.email, password=body.password,
        display_name=body.display_name, ip=_ip(request),
    )
    return user


@router.post("/login", response_model=TokenPair)
@limiter.limit(settings.LOGIN_RATE_LIMIT)
def login(request: Request, body: LoginRequest, db: Session = Depends(get_db)):
    return AuthService(db).login(email=body.email, password=body.password, ip=_ip(request))


@router.post("/refresh", response_model=TokenPair)
@limiter.limit(settings.DEFAULT_RATE_LIMIT)
def refresh(request: Request, body: RefreshRequest, db: Session = Depends(get_db)):
    return AuthService(db).refresh(refresh_token=body.refresh_token, ip=_ip(request))


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT)
def logout(body: RefreshRequest, db: Session = Depends(get_db)):
    AuthService(db).logout(refresh_token=body.refresh_token)


@router.post("/logout-all", status_code=status.HTTP_204_NO_CONTENT)
def logout_all(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    AuthService(db).logout_all(user.id)


@router.get("/me", response_model=UserOut)
def me(user: User = Depends(get_current_user)):
    return user
