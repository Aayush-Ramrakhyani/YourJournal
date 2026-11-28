# YourJournal — Security Audit

> Covers the mandatory 19-point checklist plus the additional requirements. Each item
> states what was done, where, or an explicit justification when not applicable.
> Scope: Flutter mobile client + FastAPI backend. Date: 2026-11-28.

A journal is intensely private data, so the guiding principles are: **encrypt at rest**,
**own-data-only access**, and **the network is optional** (offline-first).

---

## The 19 checks

### 1. Row-level security
**Done (two layers).** Application layer: every `JournalRepository`/`JournalService` query
filters by `user_id` ([backend/app/repositories/journal_repo.py](backend/app/repositories/journal_repo.py)).
Database layer: PostgreSQL **RLS** policy `journal_owner_policy` on `journal_entries`
([backend/alembic/versions/0001_initial.py](backend/alembic/versions/0001_initial.py)) using
`current_setting('app.current_user_id')`, with `FORCE ROW LEVEL SECURITY`. Verified by
IDOR tests in [backend/tests/test_security.py](backend/tests/test_security.py).

### 2. Authentication on every protected route
**Done.** All `/journals`, `/sync`, `/account` routes depend on `get_current_user`
([backend/app/core/deps.py](backend/app/core/deps.py)); unauthenticated requests get 401.
Tested (`test_create_requires_auth`, `test_push_requires_auth`, `test_me_requires_auth`).

### 3. Never trust the frontend
**Done.** Ownership, revisions, soft-delete, and conflict rules are all enforced
server-side in the service layer; the client cannot set `user_id`, `rev` arbitration, or
read others' rows. Admin status (`is_admin`) is server-side only.

### 4. Rate limiting
**Done.** slowapi limits on `/auth/login` (5/min), `/auth/register` (3/min), and a global
default (120/min) ([backend/app/core/rate_limit.py](backend/app/core/rate_limit.py),
[backend/app/api/routes/auth.py](backend/app/api/routes/auth.py)). Point `key_func` at
Redis for multi-instance deployments.

### 5. Input validation & sanitisation
**Done.** Pydantic v2 schemas validate types/lengths/enums on every request
([backend/app/schemas/](backend/app/schemas/)): password policy, title 1–200, content ≤50k,
mood enum, pagination bounds. Client mirrors limits. Tested (`test_empty_title_rejected`,
`test_invalid_mood_rejected`, `test_register_rejects_weak_password`).

### 6. Parameterized queries
**Done.** 100% SQLAlchemy ORM / Core — no string-built SQL anywhere. Search uses bound
`LIKE` parameters. Tested (`test_sql_injection_in_search_is_harmless`).

### 7. Secure CORS
**Done.** Explicit origin allow-list from `CORS_ORIGINS`; no wildcard with credentials;
restricted methods/headers ([backend/app/main.py](backend/app/main.py)).

### 8. HTTPS
**Done / deploy-enforced.** HSTS header emitted in production; mobile `DioClient` is
configured for an https base URL (`usesCleartextTraffic=false` on Android). TLS termination
is an infrastructure responsibility (documented in README).

### 9. IDOR prevention
**Done.** Resource fetches are `WHERE id = ? AND user_id = ?`; a foreign id returns **404**
(not 403 — avoids confirming existence). Tested across read/update/delete/export/list
([backend/tests/test_security.py](backend/tests/test_security.py)).

### 10. Disable production debug mode
**Done.** `settings.is_debug` is force-`False` in production; the global exception handler
returns a generic message and emits stack traces only in dev
([backend/app/main.py](backend/app/main.py)). Docs/OpenAPI are disabled in production.

### 11. CAPTCHA / anti-bot
**Partially / justified.** Rate limiting + strong password policy + audit logging of failed
logins are in place. A CAPTCHA hook belongs at the edge/CDN (hCaptcha/Turnstile) and is left
as a documented integration point rather than coupled into the API; registration/login are
the only public write forms and are already throttled.

### 12. Audit administrative & security actions
**Done.** `audit_logs` table records register, login, failed login, refresh, and account
deletion with actor + IP ([backend/app/services/audit.py](backend/app/services/audit.py)).

### 13. Private file storage
**Done.** Attachments are stored outside any web root, under a per-user directory with
server-generated random names, and served only via **short-lived HMAC-signed tokens**
([backend/app/core/uploads.py](backend/app/core/uploads.py),
[backend/app/api/routes/attachments.py](backend/app/api/routes/attachments.py)). Tested
(`test_download_requires_valid_token`).

### 14. Secure administrative routes
**Done (mechanism).** `require_admin` dependency enforces `is_admin` server-side
([backend/app/core/deps.py](backend/app/core/deps.py)). No admin endpoints ship yet; the
guard is ready for them. `is_admin` defaults to false and is not client-settable.

### 15. Vulnerable dependency checks
**Done (process).** All deps are pinned ([backend/requirements.txt](backend/requirements.txt),
[mobile/pubspec.yaml](mobile/pubspec.yaml)). Run `pip-audit`/`uv pip audit` and
`flutter pub outdated` in CI (commands in README). No known-vulnerable pins at authoring time.

### 16. Secure file uploads
**Done.** Validation by **magic bytes** (not Content-Type/extension), size cap, allow-listed
MIME, random server-side filename, and path-traversal rejection on download
([backend/app/core/uploads.py](backend/app/core/uploads.py)). Tested
(`test_rejects_file_with_wrong_magic_bytes`, `test_download_rejects_path_traversal`).

### 17. Dedicated security review
**Done.** This document + the 24 backend tests (auth, IDOR, injection, upload, deletion) and
the client-side protections below constitute the review. Findings were fixed in-line.

### 18. Security headers
**Done.** `Content-Security-Policy` (locked-down, JSON API), `X-Frame-Options: DENY`,
`X-Content-Type-Options: nosniff`, `Referrer-Policy`, `Permissions-Policy`, and
`Strict-Transport-Security` (prod) via middleware
([backend/app/middleware/security_headers.py](backend/app/middleware/security_headers.py)).
Tested (`test_security_headers_present`).

### 19. Webhook signature verification
**Not applicable (justified).** YourJournal has no payment/external webhooks. The HMAC
signing/verification used for attachment tokens demonstrates the same primitive is available
should webhooks be added.

---

## Additional security requirements

| Requirement | Status | Where |
|---|---|---|
| Secure token storage | ✅ | Access/refresh tokens in OS keystore via `flutter_secure_storage` ([mobile/lib/core/storage/secure_store.dart](mobile/lib/core/storage/secure_store.dart)). |
| Password hashing (Argon2) | ✅ | Argon2id ([backend/app/core/security.py](backend/app/core/security.py)); opportunistic rehash. |
| Token expiration | ✅ | Access 15 min, refresh 30 days; both carry `exp`. |
| Secure refresh handling | ✅ | Refresh tokens stored as SHA-256(jti), **rotated** on use, reuse detection → reject. Tested. |
| Session invalidation | ✅ | `logout` revokes jti; `logout-all` revokes all user sessions. |
| Secret management | ✅ | 12-factor env; prod rejects the dev JWT secret (fail-closed). |
| No hardcoded credentials | ✅ | None in source; `.env.example` holds placeholders only. |
| Safe error messages | ✅ | Generic 401 "Invalid email or password"; no stack traces in prod. |
| Secure logging | ✅ | No passwords/tokens logged ([backend/app/core/logging.py](backend/app/core/logging.py)). |
| SQL injection protection | ✅ | ORM-only (check 6). |
| Broken access control | ✅ | Ownership + RLS + admin guard (checks 1/3/9/14). |
| Sensitive data protection | ✅ | **Encryption at rest on-device** via SQLCipher + app-private storage (fixes the original's world-readable external-storage defect). |
| Secure account deletion | ✅ | Cascade delete of user → entries/tokens ([backend/app/api/routes/account.py](backend/app/api/routes/account.py)). Tested. |
| Backup security | ✅ | Backup = authenticated, per-user, encrypted-in-transit sync; export is caller-scoped. |

### Client-side protections
- **Encrypted local DB** (SQLCipher, key in keystore) — the headline fix.
- **Biometric/device-credential app lock** ([mobile/lib/app/app_lock_gate.dart](mobile/lib/app/app_lock_gate.dart)).
- **Automatic token refresh with single-retry** and session clear on failure
  ([mobile/lib/core/network/dio_client.dart](mobile/lib/core/network/dio_client.dart)).
- **No cleartext traffic** on Android; cloud base URL must be https.

## Residual risks / recommendations
- Add a WAF/edge CAPTCHA for registration if abuse is observed (check 11).
- Move rate-limit + refresh-token stores to Redis for horizontal scaling.
- Add key-rotation tooling for the SQLCipher key (re-key on passphrase change).
- Add `pip-audit` + `flutter pub outdated` to CI gates (check 15).
