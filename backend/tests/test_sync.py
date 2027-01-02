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


def test_pull_cursor_pagination_handles_identical_timestamps(client, db_engine, monkeypatch):
    from datetime import datetime, timezone
    from sqlalchemy import update
    from sqlalchemy.orm import sessionmaker
    from app.models.journal import JournalEntry

    headers, _ = auth_headers(client)
    batch = [_sync_entry(title=f"Item {i}", client_id=f"client-page-{i:04d}") for i in range(5)]
    assert client.post("/api/v1/sync/push", json={"entries": batch}, headers=headers).status_code == 200

    # Force identical updated_at on all 5 rows to exercise the (updated_at, id) tie-breaker.
    SessionCls = sessionmaker(bind=db_engine)
    same_ts = datetime(2026, 11, 28, 12, 0, 0, 123456, tzinfo=timezone.utc)
    with SessionCls() as s:
        s.execute(update(JournalEntry).values(updated_at=same_ts))
        s.commit()

    monkeypatch.setattr("app.services.sync_service._PULL_LIMIT", 2)

    seen_ids: list[str] = []
    cursor: str | None = None
    pages = 0
    while True:
        url = "/api/v1/sync/pull?since_ms=0" + (f"&cursor={cursor}" if cursor else "")
        r = client.get(url, headers=headers)
        assert r.status_code == 200
        body = r.json()
        pages += 1
        seen_ids.extend(e["client_id"] for e in body["entries"])
        if not body["has_more"]:
            assert body["next_cursor"] is None
            break
        assert body["next_cursor"] is not None
        cursor = body["next_cursor"]

    assert pages == 3
    assert len(seen_ids) == 5
    assert set(seen_ids) == {f"client-page-{i:04d}" for i in range(5)}


def test_pull_invalid_cursor_and_huge_since_ms_handled(client):
    headers, _ = auth_headers(client)
    bad_cursor = client.get("/api/v1/sync/pull?since_ms=0&cursor=not-a-valid-cursor", headers=headers)
    assert bad_cursor.status_code == 400
    assert bad_cursor.json()["error"] == "invalid_cursor"

    huge_since = client.get("/api/v1/sync/pull?since_ms=99999999999999", headers=headers)
    assert huge_since.status_code == 422


def test_push_resolves_concurrent_integrity_error(client, monkeypatch):
    headers, _ = auth_headers(client)
    created = client.post("/api/v1/journals", json=make_entry(), headers=headers).json()
    client.patch(f"/api/v1/journals/{created['id']}", json={"title": "server v2"}, headers=headers)

    from app.repositories.journal_repo import JournalRepository

    orig_get = JournalRepository.get_by_client_id
    calls = {"n": 0}

    def racy_get(self, user_id: str, client_id: str):
        calls["n"] += 1
        if calls["n"] == 1:
            return None  # simulate concurrent insert occurring after initial lookup
        return orig_get(self, user_id, client_id)

    monkeypatch.setattr(JournalRepository, "get_by_client_id", racy_get)

    r = client.post(
        "/api/v1/sync/push",
        json={"entries": [_sync_entry(rev=1, title="stale concurrent")]},
        headers=headers,
    )
    assert r.status_code == 200
    body = r.json()
    assert body["applied"] == []
    assert len(body["conflicts"]) == 1
    assert body["conflicts"][0]["server"]["title"] == "server v2"
