"""Rate limiting via slowapi (in-memory by default; point at Redis for multi-instance)."""
from __future__ import annotations

from slowapi import Limiter
from slowapi.util import get_remote_address

from app.core.config import settings

limiter = Limiter(
    key_func=get_remote_address,
    enabled=settings.RATE_LIMIT_ENABLED,
    default_limits=[settings.DEFAULT_RATE_LIMIT],
    headers_enabled=True,
)
