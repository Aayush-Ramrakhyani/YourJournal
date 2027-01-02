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

from app.core.deps import get_current_user
from app.core.uploads import (
    UploadError,
    UploadTooLargeError,
    media_type_for_name,
    read_upload_bounded,
    sign_attachment,
    user_upload_dir,
    validate_and_store,
    verify_attachment,
)
from app.models.user import User

router = APIRouter(prefix="/attachments", tags=["attachments"])


@router.post("", status_code=status.HTTP_201_CREATED)
async def upload(file: UploadFile, user: User = Depends(get_current_user)):
    try:
        data = await read_upload_bounded(file)
        meta = validate_and_store(user.id, data)
    except UploadTooLargeError as e:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, detail=str(e)
        )
    except UploadError as e:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(e))
    token = sign_attachment(user.id, meta["name"])
    return {**meta, "url": f"/api/v1/attachments/{meta['name']}?token={token}"}


@router.get("/{name}")
def download(name: str, token: str, user: User = Depends(get_current_user)):
    # Reject traversal attempts and verify the signed, time-limited token.
    if (
        not name
        or "/" in name
        or "\\" in name
        or ".." in name
        or "\x00" in name
        or Path(name).name != name
    ):
        raise HTTPException(status_code=400, detail="Invalid name")
    if not verify_attachment(user.id, name, token):
        raise HTTPException(status_code=403, detail="Invalid or expired token")
    base_dir = user_upload_dir(user.id).resolve()
    path = (base_dir / name).resolve()
    if not path.is_relative_to(base_dir) or not path.is_file():
        raise HTTPException(status_code=404, detail="Not found")
    return FileResponse(
        path,
        media_type=media_type_for_name(name),
        headers={
            "Cache-Control": "private, no-store",
            "Content-Disposition": f'inline; filename="{name}"',
        },
    )
