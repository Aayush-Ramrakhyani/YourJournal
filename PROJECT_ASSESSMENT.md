# YourJournal — Project Assessment (Phase 1)

> Investigation of the original source located at `lib/` (reference-only).
> Author: Senior Engineering Team (acting). Date: 2026-11-28.

---

## 1. Original Application Overview

**YourJournal** is a **local-only, offline mood-journaling app** built in Flutter. A user writes
dated diary entries, each tagged with a mood emoji, and can browse them as a list, on a calendar,
and through a small weekly-activity "stats" screen. There is **no account system, no network calls,
and no backend** — all data lives in a single on-device SQLite database.

The original project shipped only a `lib/` directory (13 Dart files). There was **no `pubspec.yaml`,
no `android/`/`ios/` folders, no tests, and no assets** committed, even though the UI references image
assets (`assets/images/peakpx.jpg`, `purple.jpg`, `book.png`) and a custom font (`Italianno`).

### File inventory

| File | Responsibility |
|------|----------------|
| `main.dart` | App entry, `MaterialApp`, M3 dark theme seeded from `#041B2E`, portrait-lock. |
| `models/journal.dart` | `Journal` immutable model + `fromRow` SQLite mapper. |
| `crud/const.dart` | SQL `CREATE TABLE` string + column name constants. |
| `crud/crud_exceptions.dart` | 7 marker exception classes. |
| `crud/journal_services.dart` | `EntryService` singleton: sqflite open/CRUD + a broadcast stream. |
| `helpers/constants.dart` | Mood enum, date/emoji helpers, and most shared widgets. |
| `screens/home_screen.dart` | Entry list, in-memory search, FAB, bottom nav buttons. |
| `screens/add_journal.dart` | Create entry (title/content/mood/date). |
| `screens/edit_journal.dart` | Edit entry. |
| `screens/view_journal.dart` | Read-only entry + edit/delete actions. |
| `screens/calendar.dart` | `table_calendar`, entries-per-day, add-for-day. |
| `screens/mine.dart` | "Stats": total count + weekly entry-count strip. |
| `widgets/journal_card.dart` | Entry card (list + calendar variants). |
| `widgets/pop_up.dart` | Mood picker bottom sheet. |

### Third-party packages used (inferred from imports)

`sqflite`, `path`, `path_provider`, `fluttertoast`, `table_calendar`, plus Flutter SDK
(`material`, `cupertino`, `services`, `dart:ui`).

---

## 2. Discovered Features & Business Logic

1. **Create / Read / Update / Delete** journal entries.
2. **Mood tagging** — 6 fixed moods (`neutral, happy, veryHappy, sad, angry, crying`) rendered as emoji.
3. **Date assignment** — each entry has a user-chosen calendar date.
4. **List view** — all entries sorted by `day` descending.
5. **Search** — case-insensitive substring match over title + content, in memory.
6. **Calendar view** — days that contain entries are marked; tapping a day lists that day's entries;
   empty days offer an "Add entry" shortcut.
7. **Weekly stats** — total entry count + a 7-day strip showing entries-per-day, with prev/next week paging.
8. **Delete confirmation dialog** before destructive delete.

### Data model (as-built)

`journal(id INTEGER PK AUTOINCREMENT, title TEXT NOT NULL, subtitle TEXT, date TEXT NOT NULL,
mood TEXT NOT NULL, day TEXT NOT NULL)`

- `title` — entry title.
- `subtitle` — the body/content (misnamed).
- `date` — **full** `DateTime.millisecondsSinceEpoch` as a string (the user's chosen date; time-of-day
  is captured but never meaningfully displayed).
- `day` — UTC-midnight `millisecondsSinceEpoch` string, used as a day bucket for calendar/stats grouping.
- `mood` — the enum `.name`.

### Persistence

`EntryService` is a singleton that opens the DB at `getExternalStorageDirectory()/journal.db`,
keeps an in-memory `List<Journal>` cache, and exposes a broadcast `Stream<List<Journal>>`
(largely unused — screens mostly re-query with `FutureBuilder`).

---

## 3. Integrations

**None.** No REST, Firebase, Supabase, WebSocket, cloud storage, analytics, or auth. Fully offline/local.

---

## 4. Identified Problems

### Correctness / architecture
- **`setState()` called inside `build()`** — `add_journal.dart:175` (`if (widget.fromCalendar) setState(...)`)
  and implicitly through rebuild-on-future patterns. Anti-pattern; can cause rebuild loops / jank.
- **`FutureBuilder` re-runs `getAllEntries()` on every rebuild** (home, calendar, stats) — redundant DB
  reads; the existing broadcast stream is never used to drive the list. Each `NoOfEntries` widget on the
  stats screen fires its **own** `getEntriesOfDay` future (7 queries/week + more).
- **`EditJournal._day` ordering** — `_day` is assigned in `build()` and read in `_save`; fragile coupling.
- **Silent failure** — `// ignore_for_file: empty_catches` and `_ensureDbIsOpen` swallow `DatabaseAlreadyOpen`;
  real errors (corrupt DB, disk full) surface only as a spinner that never resolves.
- **No error UI** — calendar's inner builder returns a bare "Something went wrong !!" on any non-data state.
- **Fragile parsing** — `int.parse(b.day)` with no guard; a bad row crashes sort/compare.
- **Constructor-time side effects** — `EntryService._sharedInstance()` kicks off async `_ensureDbIsOpen()`
  with no await/ready signal.

### Security / privacy  (critical for a journal)
- **Data stored in external storage** (`getExternalStorageDirectory`) — on many Android devices this is
  **world-readable/other-app-accessible**; a *private diary* is exposed to any app with storage access.
- **No encryption at rest.**
- **No app lock** (PIN/biometric) — anyone with the unlocked phone reads the diary.
- **No backup/recovery** — uninstall or device loss = permanent data loss.

### UX / UI
- **Missing assets** — background images and the `Italianno` font are referenced but not present,
  so the original would not even build/run as shipped.
- **Hard-coded colors** (`Color.fromARGB(255, 4, 27, 46)` repeated ~15×); no design-system/token layer.
- **No light mode**, no accessibility sizing, no empty/loading/error states beyond a spinner.
- **Overlap risks** — fixed `SizedBox(height: screen*.89)` and absolute margins assume one screen size.
- **Typo** — "A Dairy Means Yes Indeed" (should be *Diary*).

### Project hygiene
- No `pubspec.yaml`, no platform folders, no tests, no CI, no analysis options.
- `subtitle` column name misrepresents "content".

---

## 5. Recommended Improvements

1. **Offline-first, encrypted local store** as the source of truth (SQLCipher-backed Drift), stored in
   app-private storage — fixes the single biggest privacy flaw.
2. **Optional cloud account + sync/backup** via a new **Python FastAPI backend** (accounts, backup,
   cross-device, recovery) — the features the prompt calls out as valuable for a journal, implemented
   without making offline writing depend on the network.
3. **Riverpod** state management with a clean **feature-first** architecture (data/domain/presentation).
4. **Design system**: color/spacing/typography tokens, light+dark themes, reusable components, proper
   empty/loading/error states.
5. **Meaningful animations**: Hero entry→detail, staggered list reveal, save-success feedback, page/sheet transitions, skeleton loaders.
6. **App lock** (biometric/PIN) + secure token storage.
7. **Reliability**: autosave + draft recovery, debounced sync, conflict handling (no silent overwrites),
   duplicate-submit guards, timezone-safe day bucketing.
8. **Tests**: unit/widget/integration (Flutter) + pytest (backend).
9. **Keep feature parity** with the original (moods, calendar, stats, search) and extend only where
   clearly valuable (tags/favorites/attachments evaluated per the brief).

---

## 6. Proposed New Architecture

### Mobile (`mobile/`) — offline-first, feature-first + Riverpod
```
lib/
  app/            # App widget, root router wiring, bootstrap
  core/           # config, constants, errors, network (Dio), routing (go_router),
                  # theme (design tokens), utils, shared widgets
  features/
    auth/         # optional cloud account (login/register/session)
    journal/      # CRUD, editor, list, detail — the heart of the app
    calendar/     # calendar browsing
    stats/        # insights / mood analytics
    search/       # search & filter
    settings/     # theme, app-lock, sync, export, account deletion
  shared/         # cross-feature models/widgets
```
- **Local source of truth:** Drift (SQLite) + SQLCipher encryption, app-private dir.
- **Sync:** background push/pull to backend with `updatedAt`/soft-delete + last-writer-wins *per field-safe*
  merge and conflict surfacing; offline queue.

### Backend (`backend/`) — FastAPI clean architecture
```
app/
  api/            # versioned routers (auth, journals, sync, account)
  core/           # settings, security (Argon2/JWT), rate-limit, logging
  db/             # engine/session, base
  models/         # SQLAlchemy 2.x ORM (+ PostgreSQL RLS)
  schemas/        # Pydantic v2 request/response
  repositories/   # data access
  services/       # business logic
  middleware/     # security headers, request-id
tests/            # pytest
alembic/          # migrations
```
- PostgreSQL 15+, SQLAlchemy 2.x, Alembic, Pydantic v2, Argon2 hashing, JWT access+refresh,
  per-user row ownership + **RLS**, rate limiting, input validation, secure file uploads for attachments.

### Key product decisions (derived from source, not invented)
- The original is **local & private**; therefore the rebuild is **offline-first** — the network is
  strictly optional. A backend is added **only** for account/backup/sync/recovery value named in the brief.
- Preserve the original's exact mood set and date/day bucketing semantics for data-migration continuity.
- Fix the privacy defect by moving storage to encrypted app-private space (non-negotiable for a diary).

---

## 7. Feature Parity Matrix (original → rebuild)

| Original | Rebuild |
|---|---|
| Create/edit/delete/view entry | ✅ preserved, hardened (autosave, draft recovery) |
| 6 moods | ✅ preserved exactly |
| Entry list + sort | ✅ preserved (reactive via Riverpod stream) |
| Search | ✅ preserved + extended (filter by mood/date) |
| Calendar | ✅ preserved, redesigned |
| Weekly stats | ✅ preserved + richer mood insights |
| Local SQLite | ✅ replaced with encrypted Drift (app-private) |
| — (none) | ➕ optional account, cloud sync/backup, export, app-lock |

This assessment gates implementation; see `TECHNICAL_DECISIONS.md` for the running change log.
