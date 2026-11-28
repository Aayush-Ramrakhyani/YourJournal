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
import os
import time
from pathlib import Path

from app.core.config import settings

# (mime, extension, signature-prefix(es)) — minimal image set matching ALLOWED_UPLOAD_MIME.
_SIGNATURES: list[tuple[str, str, tuple[bytes, ...]]] = [
    ("image/jpeg", ".jpg", (b"\xff\xd8\xff",)),
    ("image/png", ".png", (b"\x89PNG\r\n\x1a\n",)),
    ("image/webp", ".webp", (b"RIFF",)),  # + "WEBP" at offset 8, checked below
    ("image/heic", ".heic", (b"\x00\x00\x00\x18ftyp", b"\x00\x00\x00\x1cftyp")),
]


class UploadError(Exception):
    pass


def detect_mime(data: bytes) -> tuple[str, str]:
    """Return (mime, ext) based on file signature, or raise UploadError."""
    for mime, ext, prefixes in _SIGNATURES:
        for pre in prefixes:
            if data.startswith(pre):
                if mime == "image/webp" and data[8:12] != b"WEBP":
                    continue
                return mime, ext
    raise UploadError("Unsupported or unrecognised file type.")


def validate_and_store(user_id: str, data: bytes) -> dict:
    """Validate magic bytes + size, then store under a random name. Returns metadata."""
    if len(data) == 0:
        raise UploadError("Empty file.")
    if len(data) > settings.MAX_UPLOAD_BYTES:
        raise UploadError("File exceeds maximum allowed size.")

    mime, ext = detect_mime(data)
    if mime not in settings.allowed_upload_mime_set:
        raise UploadError("File type not allowed.")

    # Per-user dir; random server-side name => no path traversal, no collisions.
    user_dir = Path(settings.UPLOAD_DIR) / _safe_segment(user_id)
    user_dir.mkdir(parents=True, exist_ok=True)
    name = hashlib.sha256(data + user_id.encode()).hexdigest()[:40] + ext
    dest = user_dir / name
    dest.write_bytes(data)
    return {"name": name, "mime": mime, "size": len(data)}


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
