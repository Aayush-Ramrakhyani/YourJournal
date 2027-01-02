"""Secure upload tests: signature validation, size cap, traversal, signed access."""
from __future__ import annotations

import io

import pytest

from app.core.config import settings
from tests.conftest import auth_headers

PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 64
JPEG = b"\xff\xd8\xff\xe0" + b"\x00" * 32
WEBP = b"RIFF\x24\x00\x00\x00WEBP" + b"\x00" * 16
HEIC_DIRECT = b"\x00\x00\x00\x14ftypheic\x00\x00\x00\x00heic"
HEIC_MIF1 = b"\x00\x00\x00\x20ftypmif1\x00\x00\x00\x00mif1heic\x00\x00\x00\x00"
FAKE_MP4 = b"\x00\x00\x00\x18ftypmp42\x00\x00\x00\x00mp42isom"
FAKE = b"this is not an image, just text pretending via filename.png"


@pytest.fixture(autouse=True)
def _isolated_upload_dir(tmp_path, monkeypatch):
    monkeypatch.setattr(settings, "UPLOAD_DIR", str(tmp_path))


def _upload(client, headers, content, filename="pic.png", ctype="image/png"):
    return client.post(
        "/api/v1/attachments",
        files={"file": (filename, io.BytesIO(content), ctype)},
        headers=headers,
    )


def test_valid_png_upload_and_signed_download(client):
    headers, _ = auth_headers(client)
    r = _upload(client, headers, PNG)
    assert r.status_code == 201
    body = r.json()
    assert body["mime"] == "image/png"
    # Download via returned signed URL.
    dl = client.get(body["url"], headers=headers)
    assert dl.status_code == 200
    assert dl.headers.get("content-type", "").startswith("image/png")
    assert dl.headers.get("cache-control") == "private, no-store"


def test_valid_jpeg_webp_and_heic_variants_accepted_and_mp4_rejected(client):
    headers, _ = auth_headers(client)
    assert _upload(client, headers, JPEG, filename="a.jpg", ctype="image/jpeg").status_code == 201
    assert _upload(client, headers, WEBP, filename="b.webp", ctype="image/webp").status_code == 201
    assert _upload(client, headers, HEIC_DIRECT, filename="c.heic", ctype="image/heic").status_code == 201
    assert _upload(client, headers, HEIC_MIF1, filename="d.heic", ctype="image/heic").status_code == 201

    assert _upload(client, headers, b"RIFF\x00\x00\x00\x00", filename="bad.webp").status_code == 400
    assert _upload(client, headers, FAKE_MP4, filename="bad.heic").status_code == 400


def test_rejects_oversized_upload_via_streaming_cap(client, monkeypatch):
    monkeypatch.setattr(settings, "MAX_UPLOAD_BYTES", 64)
    headers, _ = auth_headers(client)
    oversized = b"\x89PNG\r\n\x1a\n" + b"\x00" * 128
    r = _upload(client, headers, oversized)
    assert r.status_code == 413


def test_rejects_file_with_wrong_magic_bytes(client):
    headers, _ = auth_headers(client)
    # Lies about type via filename/content-type; real bytes aren't a PNG.
    r = _upload(client, headers, FAKE, filename="evil.png", ctype="image/png")
    assert r.status_code == 400


def test_download_requires_valid_token(client):
    headers, _ = auth_headers(client)
    body = _upload(client, headers, PNG).json()
    name = body["name"]
    r = client.get(f"/api/v1/attachments/{name}?token=bad.token", headers=headers)
    assert r.status_code == 403


def test_download_rejects_path_traversal(client):
    headers, _ = auth_headers(client)
    r = client.get("/api/v1/attachments/..%2f..%2fsecret?token=x", headers=headers)
    assert r.status_code in (400, 404)


def test_upload_requires_auth(client):
    r = client.post("/api/v1/attachments",
                    files={"file": ("p.png", io.BytesIO(PNG), "image/png")})
    assert r.status_code == 401
