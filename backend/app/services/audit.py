"""Thin helper to record audit events."""
from __future__ import annotations

from sqlalchemy.orm import Session

from app.models.audit_log import AuditLog


def record(
    db: Session,
    *,
    action: str,
    actor_user_id: str | None = None,
    target: str = "",
    ip: str = "",
    detail: str = "",
) -> None:
    db.add(
        AuditLog(
            action=action,
            actor_user_id=actor_user_id,
            target=target[:128],
            ip=ip[:64],
            detail=detail[:512],
        )
    )
