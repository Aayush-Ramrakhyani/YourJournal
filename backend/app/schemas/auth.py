"""Auth request/response schemas with strict validation."""
from __future__ import annotations

import re

from pydantic import BaseModel, EmailStr, Field, field_validator

# At least 8 chars, with a letter and a digit. Length-capped to bound Argon2 work.
_PASSWORD_RE = re.compile(r"^(?=.*[A-Za-z])(?=.*\d).{8,128}$")


class RegisterRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    display_name: str = Field(default="", max_length=80)

    @field_validator("password")
    @classmethod
    def _strong(cls, v: str) -> str:
        if not _PASSWORD_RE.match(v):
            raise ValueError("Password must be 8-128 chars and include a letter and a number.")
        return v

    @field_validator("display_name")
    @classmethod
    def _clean_name(cls, v: str) -> str:
        return v.strip()


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=128)


class RefreshRequest(BaseModel):
    refresh_token: str = Field(min_length=10, max_length=4096)


class TokenPair(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int  # access token lifetime in seconds
