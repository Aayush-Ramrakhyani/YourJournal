"""Authentication & session tests."""
from __future__ import annotations

from tests.conftest import auth_headers, login, register


def test_register_returns_user_without_password(client):
    r = register(client)
    assert r.status_code == 201
    body = r.json()
    assert body["email"] == "a@example.com"
    assert "password" not in body and "password_hash" not in body


def test_register_duplicate_email_conflicts(client):
    register(client)
    r = register(client)
    assert r.status_code == 409


def test_register_rejects_weak_password(client):
    r = client.post("/api/v1/auth/register",
                    json={"email": "b@example.com", "password": "short", "display_name": ""})
    assert r.status_code == 422


def test_login_success_returns_token_pair(client):
    register(client)
    r = login(client)
    assert r.status_code == 200
    body = r.json()
    assert body["access_token"] and body["refresh_token"]
    assert body["token_type"] == "bearer"


def test_login_wrong_password_is_401_and_generic(client):
    register(client)
    r = login(client, password="WrongPass123")
    assert r.status_code == 401
    assert r.json()["detail"] == "Invalid email or password."


def test_me_requires_auth(client):
    assert client.get("/api/v1/auth/me").status_code == 401


def test_me_returns_current_user(client):
    headers, _ = auth_headers(client)
    r = client.get("/api/v1/auth/me", headers=headers)
    assert r.status_code == 200
    assert r.json()["email"] == "a@example.com"


def test_refresh_rotates_and_revokes_old_token(client):
    _, tokens = auth_headers(client)
    old_refresh = tokens["refresh_token"]
    r = client.post("/api/v1/auth/refresh", json={"refresh_token": old_refresh})
    assert r.status_code == 200
    # Old refresh token must now be rejected (rotation).
    again = client.post("/api/v1/auth/refresh", json={"refresh_token": old_refresh})
    assert again.status_code == 401


def test_logout_all_invalidates_refresh(client):
    headers, tokens = auth_headers(client)
    assert client.post("/api/v1/auth/logout-all", headers=headers).status_code == 204
    r = client.post("/api/v1/auth/refresh", json={"refresh_token": tokens["refresh_token"]})
    assert r.status_code == 401


def test_tampered_access_token_rejected(client):
    headers, _ = auth_headers(client)
    bad = headers["Authorization"] + "tampered"
    assert client.get("/api/v1/auth/me", headers={"Authorization": bad}).status_code == 401


def test_register_handles_concurrent_integrity_error(client, monkeypatch):
    register(client, email="race@example.com")

    from app.repositories.user_repo import UserRepository

    monkeypatch.setattr(UserRepository, "get_by_email", lambda self, email: None)
    r = register(client, email="race@example.com")
    assert r.status_code == 409
    assert r.json()["error"] == "email_exists"
