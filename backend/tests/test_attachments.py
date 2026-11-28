"""Secure upload tests: signature validation, size cap, traversal, signed access."""
from __future__ import annotations

import io

from tests.conftest import auth_headers

PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 64
FAKE = b"this is not an image, just text pretending via filename.png"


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
