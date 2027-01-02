"""Security-focused tests: IDOR prevention, access control, account deletion, injection."""
from __future__ import annotations

from types import SimpleNamespace
from unittest.mock import MagicMock

from app.core.deps import get_current_user
from app.db.session import _apply_rls_on_begin, set_rls_user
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


def test_account_deletion_removes_data(client, tmp_path, monkeypatch):
    import io
    from pathlib import Path
    from app.core.config import settings

    monkeypatch.setattr(settings, "UPLOAD_DIR", str(tmp_path))
    headers, _ = auth_headers(client)
    client.post("/api/v1/journals", json=make_entry(), headers=headers)
    png = b"\x89PNG\r\n\x1a\n" + b"\x00" * 64
    up = client.post(
        "/api/v1/attachments",
        files={"file": ("pic.png", io.BytesIO(png), "image/png")},
        headers=headers,
    )
    assert up.status_code == 201
    assert any(Path(tmp_path).rglob("*.png"))

    assert client.delete("/api/v1/account", headers=headers).status_code == 204
    # Token's user no longer exists -> unauthorized, and private files are purged.
    assert client.get("/api/v1/auth/me", headers=headers).status_code == 401
    assert not any(Path(tmp_path).rglob("*"))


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


def test_get_current_user_binds_rls_user_on_session(client, db_engine):
    from sqlalchemy.orm import sessionmaker

    headers, _ = auth_headers(client, email="rls@example.com")
    SessionCls = sessionmaker(bind=db_engine, autoflush=False, autocommit=False)
    with SessionCls() as db:
        user = get_current_user(authorization=headers["Authorization"], db=db)
        assert db.info.get("rls_user_id") == user.id


def test_rls_helper_executes_set_config_for_postgresql_dialect():
    pg_session = MagicMock()
    pg_session.info = {}
    pg_session.in_transaction.return_value = True
    pg_session.get_bind.return_value = SimpleNamespace(
        dialect=SimpleNamespace(name="postgresql")
    )

    set_rls_user(pg_session, "user-123")
    assert pg_session.info["rls_user_id"] == "user-123"
    pg_session.execute.assert_called_once()
    stmt, params = pg_session.execute.call_args.args
    assert "set_config('app.current_user_id', :uid, true)" in str(stmt)
    assert params == {"uid": "user-123"}

    # Subsequent transaction on the same session (e.g. post-commit refresh) re-applies RLS.
    pg_conn = MagicMock()
    pg_conn.dialect = SimpleNamespace(name="postgresql")
    _apply_rls_on_begin(pg_session, None, pg_conn)
    pg_conn.execute.assert_called_once()
    c_stmt, c_params = pg_conn.execute.call_args.args
    assert "set_config('app.current_user_id', :uid, true)" in str(c_stmt)
    assert c_params == {"uid": "user-123"}

    # Unbound session or SQLite connection executes nothing.
    sqlite_conn = MagicMock()
    sqlite_conn.dialect = SimpleNamespace(name="sqlite")
    _apply_rls_on_begin(pg_session, None, sqlite_conn)
    sqlite_conn.execute.assert_not_called()

    pg_session.info.pop("rls_user_id")
    pg_conn.execute.reset_mock()
    _apply_rls_on_begin(pg_session, None, pg_conn)
    pg_conn.execute.assert_not_called()
