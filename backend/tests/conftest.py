"""
Pytest fixtures. Uses an in-memory SQLite DB (shared across connections) so tests
run with zero external services. Application-layer ownership is what we assert here;
PostgreSQL RLS is an additional production-only layer documented in SECURITY_AUDIT.md.
"""
from __future__ import annotations

import os

os.environ.setdefault("ENVIRONMENT", "test")
os.environ.setdefault("DATABASE_URL", "sqlite+pysqlite:///:memory:")
os.environ.setdefault("JWT_SECRET_KEY", "test-secret-key-not-for-production-use-only")
os.environ.setdefault("RATE_LIMIT_ENABLED", "false")

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.db import session as session_module
from app.db.base import Base
from app.db.session import get_db
from app.main import app


@pytest.fixture()
def db_engine():
    engine = create_engine(
        "sqlite+pysqlite:///:memory:",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,  # one shared in-memory DB for the whole test
    )
    Base.metadata.create_all(engine)
    yield engine
    Base.metadata.drop_all(engine)
    engine.dispose()


@pytest.fixture()
def client(db_engine):
    TestingSession = sessionmaker(bind=db_engine, autoflush=False, autocommit=False)

    def override_get_db():
        db = TestingSession()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = override_get_db
    # Point module-level SessionLocal at the test DB too (services use get_db via DI only,
    # but keep it consistent).
    session_module.SessionLocal = TestingSession
    with TestClient(app) as c:
        yield c
    app.dependency_overrides.clear()


# --- helpers ---

def register(client, email="a@example.com", password="Password123", name="Tester"):
    return client.post("/api/v1/auth/register",
                       json={"email": email, "password": password, "display_name": name})


def login(client, email="a@example.com", password="Password123"):
    r = client.post("/api/v1/auth/login", json={"email": email, "password": password})
    return r


def auth_headers(client, email="a@example.com", password="Password123", name="Tester"):
    register(client, email, password, name)
    tokens = login(client, email, password).json()
    return {"Authorization": f"Bearer {tokens['access_token']}"}, tokens


def make_entry(title="Hello", client_id="client-0001-abcd"):
    return {
        "client_id": client_id,
        "title": title,
        "content": "today was fine",
        "mood": "happy",
        "entry_date_ms": 1764288000000,
        "day_bucket_ms": 1764201600000,
        "is_favorite": False,
    }
