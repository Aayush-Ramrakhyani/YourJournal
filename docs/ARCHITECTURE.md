# Architecture Overview

A one-page map of how YourJournal fits together. Details live in
[../TECHNICAL_DECISIONS.md](../TECHNICAL_DECISIONS.md).

## High level
```
┌─────────────────────────────┐          ┌──────────────────────────────┐
│          Mobile (Flutter)    │          │        Backend (FastAPI)     │
│                              │          │                              │
│  presentation (widgets)      │          │  api/routes  ── deps(auth)   │
│        │ Riverpod            │          │     │                        │
│  application (controllers)   │          │  services (business logic)   │
│        │                     │  HTTPS   │     │                        │
│  domain (models, JournalStore)│◀───────▶│  repositories (ORM)          │
│        │                     │  JSON    │     │                        │
│  data: JournalRepository     │  +JWT    │  SQLAlchemy 2 models + RLS   │
│   └─ Drift + SQLCipher (enc) │          │     │                        │
│      (SOURCE OF TRUTH)       │          │  PostgreSQL                  │
└─────────────────────────────┘          └──────────────────────────────┘
        (works fully offline)                (optional: backup + sync)
```

## Mobile layering (per feature)
- **domain** — pure models (`JournalEntry`, `Mood`) + the `JournalStore` interface.
- **data** — `JournalRepository` (Drift/SQLCipher) implementing `JournalStore`.
- **application** — Riverpod controllers/providers (list/search, editor+autosave, auth, sync, settings).
- **presentation** — screens & widgets, theme tokens, routing.

The **local encrypted DB is the single source of truth**. Reads are reactive Drift streams,
so any write updates every listening screen instantly. The backend is optional; when signed
in, a conflict-aware delta sync pushes dirty rows and pulls changes.

## Backend layering
`api → services → repositories → models (SQLAlchemy) → PostgreSQL`, with
`core/` (config, security, rate-limit, deps) and `middleware/` (security headers). Ownership
is enforced in repositories **and** by PostgreSQL row-level security.

## Sync protocol (summary)
1. Client pushes dirty entries (keyed by `client_id`, with `rev`).
2. Server applies when `client.rev ≥ server.rev`; otherwise returns a **conflict** (server
   version) without overwriting — no silent data loss.
3. Client pulls everything changed since its cursor (`server_time_ms`) and reconciles.
