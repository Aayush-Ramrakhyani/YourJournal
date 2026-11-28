"""Journal CRUD + validation tests."""
from __future__ import annotations

from tests.conftest import auth_headers, make_entry


def test_create_and_get_entry(client):
    headers, _ = auth_headers(client)
    r = client.post("/api/v1/journals", json=make_entry(), headers=headers)
    assert r.status_code == 201
    entry = r.json()
    assert entry["title"] == "Hello" and entry["rev"] == 1

    got = client.get(f"/api/v1/journals/{entry['id']}", headers=headers)
    assert got.status_code == 200
    assert got.json()["id"] == entry["id"]


def test_create_is_idempotent_on_client_id(client):
    headers, _ = auth_headers(client)
    first = client.post("/api/v1/journals", json=make_entry(), headers=headers).json()
    second = client.post("/api/v1/journals", json=make_entry(), headers=headers).json()
    assert first["id"] == second["id"]  # no duplicate created


def test_list_pagination_and_search(client):
    headers, _ = auth_headers(client)
    for i in range(3):
        client.post("/api/v1/journals",
                    json=make_entry(title=f"Entry {i}", client_id=f"client-{i:04d}-aaaa"),
                    headers=headers)
    page = client.get("/api/v1/journals?limit=2", headers=headers).json()
    assert page["meta"]["total"] == 3 and len(page["items"]) == 2

    found = client.get("/api/v1/journals?q=Entry 1", headers=headers).json()
    assert found["meta"]["total"] == 1


def test_update_increments_rev(client):
    headers, _ = auth_headers(client)
    entry = client.post("/api/v1/journals", json=make_entry(), headers=headers).json()
    r = client.patch(f"/api/v1/journals/{entry['id']}",
                     json={"title": "Updated", "is_favorite": True}, headers=headers)
    assert r.status_code == 200
    assert r.json()["title"] == "Updated" and r.json()["rev"] == 2


def test_delete_is_soft_and_hides_entry(client):
    headers, _ = auth_headers(client)
    entry = client.post("/api/v1/journals", json=make_entry(), headers=headers).json()
    assert client.delete(f"/api/v1/journals/{entry['id']}", headers=headers).status_code == 204
    assert client.get(f"/api/v1/journals/{entry['id']}", headers=headers).status_code == 404


def test_create_requires_auth(client):
    assert client.post("/api/v1/journals", json=make_entry()).status_code == 401


def test_empty_title_rejected(client):
    headers, _ = auth_headers(client)
    bad = make_entry()
    bad["title"] = ""
    assert client.post("/api/v1/journals", json=bad, headers=headers).status_code == 422


def test_invalid_mood_rejected(client):
    headers, _ = auth_headers(client)
    bad = make_entry()
    bad["mood"] = "ecstatic"  # not in enum
    assert client.post("/api/v1/journals", json=bad, headers=headers).status_code == 422
