"""Security-focused tests: IDOR prevention, access control, account deletion, injection."""
from __future__ import annotations

from tests.conftest import auth_headers, make_entry


def test_idor_cannot_read_another_users_entry(client):
    # User A creates an entry.
    headers_a, _ = auth_headers(client, email="a@example.com")
    entry = client.post("/api/v1/journals", json=make_entry(), headers=headers_a).json()

    # User B must not be able to read it by id.
    headers_b, _ = auth_headers(client, email="b@example.com")
    r = client.get(f"/api/v1/journals/{entry['id']}", headers=headers_b)
    assert r.status_code == 404  # not 403 — don't confirm existence


def test_idor_cannot_update_or_delete_another_users_entry(client):
    headers_a, _ = auth_headers(client, email="a@example.com")
    entry = client.post("/api/v1/journals", json=make_entry(), headers=headers_a).json()

    headers_b, _ = auth_headers(client, email="b@example.com")
    assert client.patch(f"/api/v1/journals/{entry['id']}",
                        json={"title": "hacked"}, headers=headers_b).status_code == 404
    assert client.delete(f"/api/v1/journals/{entry['id']}",
                         headers=headers_b).status_code == 404

    # Entry untouched for owner A.
    assert client.get(f"/api/v1/journals/{entry['id']}", headers=headers_a).json()["title"] == "Hello"


def test_list_is_scoped_to_caller(client):
    headers_a, _ = auth_headers(client, email="a@example.com")
    client.post("/api/v1/journals", json=make_entry(), headers=headers_a)

    headers_b, _ = auth_headers(client, email="b@example.com")
    page = client.get("/api/v1/journals", headers=headers_b).json()
    assert page["meta"]["total"] == 0


def test_sql_injection_in_search_is_harmless(client):
    headers, _ = auth_headers(client)
    client.post("/api/v1/journals", json=make_entry(), headers=headers)
    # Parameterized queries -> this is treated as a literal search string, not SQL.
    r = client.get("/api/v1/journals?q=' OR '1'='1", headers=headers)
    assert r.status_code == 200
    assert r.json()["meta"]["total"] == 0


def test_account_deletion_removes_data(client):
    headers, _ = auth_headers(client)
    client.post("/api/v1/journals", json=make_entry(), headers=headers)
    assert client.delete("/api/v1/account", headers=headers).status_code == 204
    # Token's user no longer exists -> unauthorized.
    assert client.get("/api/v1/auth/me", headers=headers).status_code == 401


def test_export_returns_only_own_data(client):
    headers_a, _ = auth_headers(client, email="a@example.com")
    client.post("/api/v1/journals", json=make_entry(), headers=headers_a)
    headers_b, _ = auth_headers(client, email="b@example.com")

    export_b = client.get("/api/v1/account/export", headers=headers_b).json()
    assert export_b["entries"] == []
    assert export_b["account"]["email"] == "b@example.com"


def test_security_headers_present(client):
    r = client.get("/api/v1/health")
    assert r.headers.get("X-Content-Type-Options") == "nosniff"
    assert r.headers.get("X-Frame-Options") == "DENY"
    assert "Content-Security-Policy" in r.headers
