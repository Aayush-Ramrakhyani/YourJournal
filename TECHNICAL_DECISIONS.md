# YourJournal — Technical Decisions Log

> The authoritative, running history of every significant decision in the rebuild.
> Append-only; newest sections at the bottom of each phase. See `PROJECT_ASSESSMENT.md`
> for the Phase-1 investigation and `SECURITY_AUDIT.md` for the security verification.

---

## Decision summary (quick reference)

| Area | Choice | Why |
|---|---|---|
| Mobile arch | Feature-first + Riverpod | Scales; separates UI/domain/data; testable. |
| Local store | Drift (SQLite) + SQLCipher, app-private | Reactive queries; fixes world-readable-storage privacy defect. |
| Sync model | Offline-first, optional cloud | Original is local; writing must never depend on network. |
| Backend | FastAPI + SQLAlchemy 2 + PostgreSQL + Alembic | Brief's preferred stack; clean layered architecture. |
| Auth | JWT access+refresh, Argon2id hashing | Standard, secure, revocable sessions. |
| Access control | Per-user ownership + PostgreSQL RLS | Defence in depth against IDOR. |
| Routing | go_router | Declarative, typed, deep-linkable. |
| Design | Token-based design system, light+dark | Replaces ~15 hard-coded colors; premium feel. |

---

## [Phase 1] Source investigation complete

**Date:** 2026-11-28
**Category:** Architecture
**Original situation:** Only a `lib/` folder (13 Dart files), no project infra, tests, assets, or backend.
**Problem identified:** Local-only mood journal with privacy defects (external-storage DB, no encryption,
no app lock), setState-in-build anti-patterns, redundant DB reads, and missing project scaffolding.
**Decision taken:** Full rebuild — offline-first encrypted mobile app + optional FastAPI backend for
accounts/sync/backup. Preserve feature parity (moods, calendar, stats, search) and original date/day
semantics; fix the privacy flaw by moving to encrypted app-private storage.
**Implementation details:** Documented in `PROJECT_ASSESSMENT.md` §4–§7.
**Files created or modified:** `PROJECT_ASSESSMENT.md`, this file.
**Reason for decision:** The source is unambiguously a private, offline diary; the rebuild keeps that
strength and removes its risks while adding the cloud value the brief calls out.
**Impact:** Gates all later work; sets architecture.
**Verification:** Read 100% of source files; toolchain confirmed (Flutter 3.44.5 / Dart 3.12.2, Python 3.13.1).
**Status:** Completed

---

## [Phase 2] Backend architecture chosen

**Date:** 2026-11-28
**Category:** Backend
**Original situation:** No backend at all.
**Problem identified:** For a diary, accounts + cloud backup + cross-device sync + recovery add real value,
but offline writing must not depend on the network.
**Decision taken:** Build a FastAPI backend as an **optional sync/backup server**, not a hard dependency.
Mobile keeps a local encrypted DB as source of truth and syncs opportunistically when signed in.
**Implementation details:** Layered app (api/core/db/models/schemas/repositories/services/middleware),
PostgreSQL with Alembic migrations, JWT auth, Argon2id, RLS, rate limiting, security headers,
delta-sync endpoints (`/sync/pull`, `/sync/push`) using `updated_at` + soft-delete tombstones.
**Files created or modified:** `backend/**` (see commit of this phase).
**Reason for decision:** Matches the brief's preferred stack and keeps the app usable fully offline.
**Impact:** Enables multi-device + recovery without compromising the offline-first promise.
**Verification:** 35 pytest tests (auth, ownership/IDOR, validation, rate-limit, sync, uploads) — all passing.
**Status:** Completed

---

## [Phase 2] slowapi + PEP 563 annotations bug (fixed)

**Date:** 2026-11-28
**Category:** Backend
**Original situation:** Auth routes decorated with `@limiter.limit` returned 422, treating
the JSON body as a query parameter.
**Problem identified:** `from __future__ import annotations` stringizes annotations; slowapi's
wrapper carries slowapi's module globals, so FastAPI could not resolve `RegisterRequest` and
fell back to query parsing. Reproduced in isolation.
**Decision taken:** Remove the future-import from the only module that both uses slowapi
decorators and typed bodies ([backend/app/api/routes/auth.py](backend/app/api/routes/auth.py)),
with a comment explaining why.
**Files created or modified:** `backend/app/api/routes/auth.py`.
**Verification:** 29 failing → 35/35 passing.
**Status:** Completed

---

## [Phase 3] Local persistence: encrypted Drift (offline-first source of truth)

**Date:** 2026-11-28
**Category:** Architecture / Security
**Original situation:** Original used `sqflite` in **external storage** (world-readable), with
redundant `getAllEntries()` calls on every rebuild and an unused broadcast stream.
**Problem identified:** Privacy defect + inefficient, non-reactive reads.
**Decision taken:** Drift (typed SQL, reactive streams) over **SQLCipher** encryption, stored
in app-private documents; key generated once and kept in the OS keystore. A `JournalStore`
interface abstracts persistence so UI/logic are DB-agnostic and testable.
**Files created or modified:** `mobile/lib/features/journal/data/local/app_database.dart`,
`.../data/journal_repository.dart`, `.../domain/journal_store.dart`,
`mobile/lib/core/storage/secure_store.dart`.
**Reason for decision:** Reactive streams eliminate redundant queries; encryption + private
storage fixes the single biggest security flaw of the original.
**Impact:** Instant UI updates on any change; private-by-default data.
**Verification:** `flutter analyze` clean; editor/filter tests use a `FakeJournalStore`.
**Status:** Completed

---

## [Phase 3] State management: Riverpod, feature-first

**Date:** 2026-11-28
**Category:** Flutter / Architecture
**Decision taken:** Riverpod (`StateNotifier`/`StreamProvider`/`Provider`) with a
feature-first tree (`core/` + `features/<name>/{data,domain,application,presentation}`).
`databaseProvider` is overridden at bootstrap (concrete encrypted DB) and in tests
(fakes/streams) — async startup stays out of the widget tree.
**Files:** `mobile/lib/core/providers.dart`, each feature's `application/` providers,
`mobile/lib/app/bootstrap.dart`.
**Reason:** Clear separation, testability, no setState-in-build anti-patterns.
**Verification:** 19 mobile tests pass; analyze clean.
**Status:** Completed

---

## [Phase 4-6] UI/UX redesign, navigation & edge-case logic

**Date:** 2026-11-28
**Category:** UI/UX
**Original situation:** Dark-only, hard-coded `Color.fromARGB` literals (~15×), missing
assets/fonts (wouldn't build), fixed pixel sizes, bare spinner states, "Dairy" typo.
**Decision taken:** A token-based **"paper & ink"** design system (warm paper / ink-night,
**marigold** accent — deliberately not the generic purple) with light+dark themes, serif
display type, reusable components, and real empty/loading/error/skeleton states. Navigation
via `go_router` with a shared fade+slide transition. `Hero`-animated mood glyphs.
**Edge cases handled:** untitled-draft guard, debounced autosave that can't overwrite with a
stale timer, idempotent create on `client_id`, soft-delete tombstones, timezone-safe
day-bucketing, graceful "entry no longer available", robust `Mood.fromId` default (original
crashed on bad rows), offline-by-default (network optional).
**Files:** `mobile/lib/core/theme/*`, `core/widgets/*`, `core/routing/app_router.dart`,
all `features/*/presentation/*`.
**Reason:** A premium, usable, accessible journal that works on all sizes and both platforms.
**Verification:** analyze clean; widget tests cover empty/list/card; manual design review.
**Status:** Completed

---

## [Phase 5] Animations

**Date:** 2026-11-28
**Category:** UI/UX
**Decision taken:** Native Flutter animations only (no extra packages): Hero mood
transition list→detail, staggered fade+slide list reveal, animated save-status indicator,
`AnimatedContainer` mood selection, growing week bars in insights, skeleton shimmer, and
go_router page transitions.
**Reason:** Meaningful, performant motion without added dependencies (brief rule #9/#11).
**Status:** Completed

---

## [Phase 7] Security

**Date:** 2026-11-28
**Category:** Security
**Decision taken:** Full implementation of the 19-point checklist + extras — see
[SECURITY_AUDIT.md](SECURITY_AUDIT.md). Headlines: SQLCipher at rest, Argon2id, rotating
refresh tokens with reuse detection, per-user ownership + PostgreSQL RLS, rate limiting,
Pydantic validation, security headers, signed private attachments, biometric app lock.
**Verification:** 24 security-relevant backend tests (IDOR, injection, uploads, deletion,
headers) passing.
**Status:** Completed

---

## [Phase 8] Testing & verification — actual results

**Date:** 2026-11-28
**Category:** Testing
**Executed and verified:**
- Backend: `pytest` → **35 passed**. `alembic upgrade head` + `downgrade base` → OK (SQLite).
- Mobile: `flutter pub get` → OK. `dart run build_runner build` → 25 outputs. `flutter analyze`
  → **No issues found**. `flutter test` → **19 passed**.
- `flutter build apk --debug` → **✓ Built build\app\outputs\flutter-apk\app-debug.apk**
  (compiles native SQLCipher; ~345s first Gradle run).
- Original reference `lib/` deleted after verification; new app is fully self-contained in `mobile/`.
**Testing strategy:** pure unit tests for logic; fakes (`FakeJournalStore`) to keep editor/
filter/sync tests free of native sqlite; widget tests with provider overrides; an
integration test for the full offline flow (device required); backend tests on in-memory
SQLite asserting application-layer ownership (RLS is the prod DB layer).
**Status:** Completed (APK build result recorded in README/this log).

---

## Known limitations & future work
- **Cloud sync** code paths are implemented and unit-tested against the backend contract but
  require a running backend + device to exercise end-to-end; the client's live sync
  scheduling (background/periodic) is manual ("Sync now") for now.
- **Integration test** and **APK build** require a device/Android toolchain respectively.
- **CAPTCHA** is a documented edge integration, not bundled (see SECURITY_AUDIT §11).
- Backend tests use SQLite; a CI job should also run them against PostgreSQL to exercise RLS.
- Future: Redis-backed rate limiting + token store; SQLCipher key rotation; attachment
  attach-to-entry UI; richer mood analytics.
