"""
Private attachment uploads.

Upload validates by magic bytes (not Content-Type), caps size, and stores under a
random, per-user name. Download requires a short-lived signed token scoped to the
owner — files are never publicly reachable.
"""
from __future__ import annotations

from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException, UploadFile, status
from fastapi.responses import FileResponse

from app.core.config import settings
from app.core.deps import get_current_user
from app.core.uploads import UploadError, sign_attachment, validate_and_store, verify_attachment
from app.models.user import User

router = APIRouter(prefix="/attachments", tags=["attachments"])


@router.post("", status_code=status.HTTP_201_CREATED)
async def upload(file: UploadFile, user: User = Depends(get_current_user)):
    data = await file.read()
    try:
        meta = validate_and_store(user.id, data)
    except UploadError as e:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(e))
    token = sign_attachment(user.id, meta["name"])
    return {**meta, "url": f"/api/v1/attachments/{meta['name']}?token={token}"}


@router.get("/{name}")
def download(name: str, token: str, user: User = Depends(get_current_user)):
    # Reject traversal attempts and verify the signed, time-limited token.
    if "/" in name or "\\" in name or ".." in name:
        raise HTTPException(status_code=400, detail="Invalid name")
    if not verify_attachment(user.id, name, token):
        raise HTTPException(status_code=403, detail="Invalid or expired token")
    safe_uid = "".join(c for c in user.id if c.isalnum())[:64]
    path = Path(settings.UPLOAD_DIR) / safe_uid / name
    if not path.is_file():
        raise HTTPException(status_code=404, detail="Not found")
    return FileResponse(path)
