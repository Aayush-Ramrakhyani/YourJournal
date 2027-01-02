"""
Secure upload handling for private journal attachments.

Defences implemented here:
- **Magic-byte sniffing** (pure-Python) — we trust the actual file signature, not the
  client-supplied Content-Type or filename extension.
- **Size cap** — enforced before writing to disk.
- **Safe storage path** — files are stored under a per-user directory with a random,
  server-generated name; the client filename is never used on disk (path-traversal safe).
- **Private storage** — files live outside any web root; access is brokered by a
  short-lived signed token (see `sign_attachment` / `verify_attachment`).
"""
from __future__ import annotations

import hashlib
import hmac
import shutil
import time
from pathlib import Path

from fastapi import UploadFile

from app.core.config import settings

_CHUNK_SIZE = 64 * 1024

_EXT_TO_MIME: dict[str, str] = {
    ".jpg": "image/jpeg",
    ".png": "image/png",
    ".webp": "image/webp",
    ".heic": "image/heic",
}

_HEIC_MAJOR_BRANDS = {b"heic", b"heix", b"hevc", b"hevx"}
_HEIC_CONTAINER_BRANDS = {b"mif1", b"msf1"}


class UploadError(Exception):
    pass


class UploadTooLargeError(UploadError):
    pass


def _is_heic(data: bytes) -> bool:
    if len(data) < 12 or data[4:8] != b"ftyp":
        return False
    box_size = int.from_bytes(data[0:4], "big")
    if box_size < 12 or box_size > 4096:
        return False
    major_brand = data[8:12]
    if major_brand in _HEIC_MAJOR_BRANDS:
        return True
    if major_brand in _HEIC_CONTAINER_BRANDS:
        end = min(box_size, len(data))
        brands = [data[i : i + 4] for i in range(16, end - 3, 4)]
        return any(b in _HEIC_MAJOR_BRANDS for b in brands)
    return False


def detect_mime(data: bytes) -> tuple[str, str]:
    """Return (mime, ext) based on file signature, or raise UploadError."""
    if data.startswith(b"\xff\xd8\xff"):
        return "image/jpeg", ".jpg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png", ".png"
    if len(data) >= 12 and data.startswith(b"RIFF") and data[8:12] == b"WEBP":
        return "image/webp", ".webp"
    if _is_heic(data):
        return "image/heic", ".heic"
    raise UploadError("Unsupported or unrecognised file type.")


def media_type_for_name(name: str) -> str:
    return _EXT_TO_MIME.get(Path(name).suffix.lower(), "application/octet-stream")


def user_upload_dir(user_id: str) -> Path:
    return Path(settings.UPLOAD_DIR) / _safe_segment(user_id)


async def read_upload_bounded(file: UploadFile, max_bytes: int | None = None) -> bytes:
    """Read an upload stream in chunks and abort as soon as it exceeds max_bytes."""
    limit = settings.MAX_UPLOAD_BYTES if max_bytes is None else max_bytes
    chunks: list[bytes] = []
    total = 0
    try:
        while True:
            chunk = await file.read(_CHUNK_SIZE)
            if not chunk:
                break
            total += len(chunk)
            if total > limit:
                raise UploadTooLargeError("File exceeds maximum allowed size.")
            chunks.append(chunk)
    finally:
        await file.close()
    return b"".join(chunks)


def validate_and_store(user_id: str, data: bytes) -> dict:
    """Validate magic bytes + size, then store under a random name. Returns metadata."""
    if len(data) == 0:
        raise UploadError("Empty file.")
    if len(data) > settings.MAX_UPLOAD_BYTES:
        raise UploadTooLargeError("File exceeds maximum allowed size.")

    mime, ext = detect_mime(data)
    if mime not in settings.allowed_upload_mime_set:
        raise UploadError("File type not allowed.")

    # Per-user dir; random server-side name => no path traversal, no collisions.
    user_dir = user_upload_dir(user_id)
    user_dir.mkdir(parents=True, exist_ok=True)
    name = hashlib.sha256(data + user_id.encode()).hexdigest()[:40] + ext
    dest = user_dir / name
    dest.write_bytes(data)
    return {"name": name, "mime": mime, "size": len(data)}


def purge_user_uploads(user_id: str) -> None:
    """Delete all stored attachment files belonging to a user."""
    user_dir = user_upload_dir(user_id)
    if user_dir.exists():
        shutil.rmtree(user_dir)


def _safe_segment(value: str) -> str:
    # Hex user-ids only; strip anything unexpected to be safe.
    return "".join(c for c in value if c.isalnum())[:64] or "unknown"


# --- short-lived signed access tokens for private files ---

def sign_attachment(user_id: str, name: str, ttl_seconds: int = 300) -> str:
    exp = int(time.time()) + ttl_seconds
    msg = f"{user_id}:{name}:{exp}".encode()
    sig = hmac.new(settings.JWT_SECRET_KEY.encode(), msg, hashlib.sha256).hexdigest()
    return f"{exp}.{sig}"


def verify_attachment(user_id: str, name: str, token: str) -> bool:
    try:
        exp_str, sig = token.split(".", 1)
        exp = int(exp_str)
    except (ValueError, AttributeError):
        return False
    if exp < int(time.time()):
        return False
    msg = f"{user_id}:{name}:{exp}".encode()
    expected = hmac.new(settings.JWT_SECRET_KEY.encode(), msg, hashlib.sha256).hexdigest()
    return hmac.compare_digest(expected, sig)
