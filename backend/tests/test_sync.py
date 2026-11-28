"""Delta-sync tests: push/pull, idempotency, and conflict (no silent overwrite)."""
from __future__ import annotations

from tests.conftest import auth_headers, make_entry


def _sync_entry(**over):
    e = make_entry()
    e.update({"is_deleted": False, "rev": 1})
    e.update(over)
    return e


def test_push_creates_entries(client):
    headers, _ = auth_headers(client)
    r = client.post("/api/v1/sync/push",
                    json={"entries": [_sync_entry()]}, headers=headers)
    assert r.status_code == 200
    body = r.json()
    assert len(body["applied"]) == 1 and body["conflicts"] == []


def test_push_is_idempotent_on_client_id(client):
    headers, _ = auth_headers(client)
    client.post("/api/v1/sync/push", json={"entries": [_sync_entry()]}, headers=headers)
    client.post("/api/v1/sync/push",
                json={"entries": [_sync_entry(rev=1, title="again")]}, headers=headers)
    page = client.get("/api/v1/journals", headers=headers).json()
    assert page["meta"]["total"] == 1  # same client_id -> one row


def test_pull_returns_changes(client):
    headers, _ = auth_headers(client)
    client.post("/api/v1/sync/push", json={"entries": [_sync_entry()]}, headers=headers)
    r = client.get("/api/v1/sync/pull?since_ms=0", headers=headers)
    assert r.status_code == 200
    assert len(r.json()["entries"]) == 1


def test_push_conflict_when_server_newer(client):
    headers, _ = auth_headers(client)
    # Create then update on server so server rev becomes 2.
    created = client.post("/api/v1/journals", json=make_entry(), headers=headers).json()
    client.patch(f"/api/v1/journals/{created['id']}",
                 json={"title": "server version"}, headers=headers)

    # Client pushes a stale rev (1) for the same client_id.
    r = client.post("/api/v1/sync/push",
                    json={"entries": [_sync_entry(rev=1, title="stale client version")]},
                    headers=headers)
    body = r.json()
    assert body["applied"] == []
    assert len(body["conflicts"]) == 1
    assert body["conflicts"][0]["reason"] == "server_newer"
    # Server content was NOT overwritten.
    assert body["conflicts"][0]["server"]["title"] == "server version"


def test_push_requires_auth(client):
    assert client.post("/api/v1/sync/push", json={"entries": []}).status_code == 401
