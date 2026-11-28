# YourJournal API Documentation

Base URL: `{host}/api/v1` — e.g. `https://api.yourjournal.app/api/v1`.
Interactive docs (non-production only): `GET /docs` (Swagger), `GET /redoc`.

All request/response bodies are JSON. Authenticated endpoints require
`Authorization: Bearer <access_token>`.

## Auth model
- **Access token** (JWT, 15 min): sent as a bearer header on every protected call.
- **Refresh token** (JWT, 30 days): exchanged at `/auth/refresh` for a new pair.
  Refresh tokens are **rotated** — the presented token is revoked and a new one issued.
  Reusing a revoked/old refresh token is rejected (401).

## Error shape
```json
{ "error": "invalid_credentials", "detail": "Invalid email or password." }
```
Validation errors use `"error": "validation_error"` with a `detail` array of field errors.

---

## Health

### `GET /health`
No auth. → `200 {"status":"ok","version":"1.0.0"}`

---

## Authentication

### `POST /auth/register`  — rate limit 3/min
```json
{ "email": "me@example.com", "password": "Secret123", "display_name": "Me" }
```
Password policy: 8–128 chars, at least one letter and one digit.
→ `201` `UserOut` `{ id, email, display_name, is_admin, created_at }`
→ `409 email_exists` if the email is taken.

### `POST /auth/login`  — rate limit 5/min
```json
{ "email": "me@example.com", "password": "Secret123" }
```
→ `200` `{ "access_token", "refresh_token", "token_type": "bearer", "expires_in": 900 }`
→ `401 invalid_credentials` (generic — never reveals which field was wrong).

### `POST /auth/refresh`
```json
{ "refresh_token": "<jwt>" }
```
→ `200` new `TokenPair`. → `401 invalid_token` if expired/revoked/reused.

### `POST /auth/logout`
Body `{ "refresh_token": "<jwt>" }`. Revokes that session. → `204`. Idempotent.

### `POST /auth/logout-all`  *(auth)*
Revokes every refresh token for the user. → `204`.

### `GET /auth/me`  *(auth)*
→ `200` `UserOut`.

---

## Journals *(all require auth; all scoped to the caller)*

`JournalOut`:
```json
{
  "id": "…", "client_id": "c_…", "title": "…", "content": "…",
  "mood": "happy", "entry_date_ms": 1764288000000, "day_bucket_ms": 1764201600000,
  "is_favorite": false, "is_deleted": false, "rev": 1,
  "created_at": "…", "updated_at": "…"
}
```
`mood` ∈ `neutral | happy | veryHappy | sad | angry | crying`.

### `POST /journals`
Body = `JournalCreate` (fields above + `client_id`). **Idempotent** on `client_id`
(a repeated create returns the existing entry). → `201` `JournalOut`.

### `GET /journals`
Query: `q` (search title/content), `mood`, `favorites_only` (bool),
`limit` (1–100, default 20), `offset` (≥0).
→ `200` `{ "items": [JournalOut], "meta": { "total", "limit", "offset" } }`.

### `GET /journals/{id}`
→ `200` `JournalOut`. → `404 not_found` if missing **or not owned** (IDOR-safe).

### `PATCH /journals/{id}`
Partial update (any subset of mutable fields). Increments `rev`. → `200` `JournalOut`.

### `DELETE /journals/{id}`
**Soft delete** (tombstone for sync). → `204`. Subsequent `GET` → `404`.

---

## Sync *(auth)*

### `POST /sync/push`
```json
{ "entries": [ { ...JournalCreate, "is_deleted": false, "rev": 3 } ] }  // ≤500 entries
```
For each entry: insert if new; update if the client's `rev` ≥ server's; otherwise it's a
**conflict** (server has a newer revision) and the server version is returned **without
being overwritten**.
→ `200`:
```json
{
  "applied": [JournalOut],
  "conflicts": [ { "client_id": "…", "reason": "server_newer", "server": JournalOut } ],
  "server_time_ms": 1764300000000
}
```

### `GET /sync/pull?since_ms={ms}`
Returns every entry (including tombstones) with `updated_at >= since_ms`, max 500.
→ `200` `{ "entries": [JournalOut], "server_time_ms", "has_more": false }`.

**Recommended client cycle:** push dirty rows → store `server_time_ms` → pull with the
previous cursor → persist the new cursor.

---

## Account *(auth)*

### `GET /account/export`
Full JSON export of the caller's account + entries (incl. deleted) — data portability.

### `DELETE /account`
Permanently deletes the account and all data (cascade). → `204`. Audited.

---

## Attachments *(auth, private)*

### `POST /attachments`  (multipart `file`)
Validated by magic bytes (jpeg/png/webp/heic), size-capped (10 MB default), stored
privately under a random per-user name.
→ `201` `{ "name", "mime", "size", "url": "/api/v1/attachments/{name}?token=<signed>" }`.

### `GET /attachments/{name}?token=<signed>`
Serves the file only with a valid, unexpired, owner-scoped HMAC token (default TTL 5 min).
→ `200` file, `403` bad/expired token, `404` not found, `400` traversal attempt.
