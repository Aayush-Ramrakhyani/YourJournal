"""
Central application configuration.

All runtime configuration is loaded from environment variables (12-factor), with
safe local defaults ONLY for non-secret values. Secrets (JWT key, DB URL) must be
provided via environment / .env and are never hard-coded.
"""
from __future__ import annotations

from functools import lru_cache
from typing import Literal

from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env", env_file_encoding="utf-8", extra="ignore"
    )

    # --- environment ---
    ENVIRONMENT: Literal["development", "staging", "production", "test"] = "development"
    # Debug is force-disabled in production regardless of this value (see is_debug).
    DEBUG: bool = True

    PROJECT_NAME: str = "YourJournal API"
    API_V1_PREFIX: str = "/api/v1"

    # --- database ---
    # Production: postgresql+psycopg://user:pass@host:5432/yourjournal
    DATABASE_URL: str = "sqlite+pysqlite:///./yourjournal.db"

    # --- security / JWT ---
    # MUST be overridden in every non-local environment. 32+ bytes of entropy.
    JWT_SECRET_KEY: str = "dev-only-insecure-change-me-in-production-0123456789"
    JWT_ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 15
    REFRESH_TOKEN_EXPIRE_DAYS: int = 30

    # --- CORS ---  (comma-separated list of exact origins; no wildcard in prod)
    CORS_ORIGINS: str = "http://localhost:3000,http://localhost:8080"

    # --- rate limiting ---
    RATE_LIMIT_ENABLED: bool = True
    LOGIN_RATE_LIMIT: str = "5/minute"
    REGISTER_RATE_LIMIT: str = "3/minute"
    DEFAULT_RATE_LIMIT: str = "120/minute"

    # --- uploads (attachments) ---
    MAX_UPLOAD_BYTES: int = 10 * 1024 * 1024  # 10 MB
    UPLOAD_DIR: str = "./private_uploads"
    ALLOWED_UPLOAD_MIME: str = "image/jpeg,image/png,image/webp,image/heic"

    @field_validator("JWT_SECRET_KEY")
    @classmethod
    def _reject_default_secret_in_prod(cls, v: str, info) -> str:
        # Fail closed: a prod deploy with the dev secret is a hard error.
        env = (info.data or {}).get("ENVIRONMENT")
        if env == "production" and "change-me" in v:
            raise ValueError("JWT_SECRET_KEY must be set in production.")
        return v

    @property
    def is_production(self) -> bool:
        return self.ENVIRONMENT == "production"

    @property
    def is_debug(self) -> bool:
        # Never expose debug / stack traces in production.
        return self.DEBUG and not self.is_production

    @property
    def cors_origins_list(self) -> list[str]:
        return [o.strip() for o in self.CORS_ORIGINS.split(",") if o.strip()]

    @property
    def allowed_upload_mime_set(self) -> set[str]:
        return {m.strip() for m in self.ALLOWED_UPLOAD_MIME.split(",") if m.strip()}

    @property
    def is_sqlite(self) -> bool:
        return self.DATABASE_URL.startswith("sqlite")


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
