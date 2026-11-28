# YourJournal

A private, **offline-first** journaling app — rebuilt from the ground up with a modern
Flutter architecture, an optional secure Python backend, a premium "paper & ink" design,
meaningful animations, and a full security pass.

Write dated entries, tag each with a mood, browse them in a list or on a calendar, and see
your writing streak and mood trends. Everything is stored **encrypted on your device**;
signing in to the optional cloud adds backup and cross-device sync.

> This repository is a complete rebuild of an earlier local-only Flutter app. See
> [PROJECT_ASSESSMENT.md](PROJECT_ASSESSMENT.md) for the investigation of the original and
> [TECHNICAL_DECISIONS.md](TECHNICAL_DECISIONS.md) for the full decision log.

---

## Features
- ✍️ Create / edit / view / delete entries with **debounced autosave** and draft safety.
- 😊 Six moods (preserved from the original) with a consistent color language.
- 🔎 Instant in-memory **search** + mood / favorites **filters**.
- 📅 **Calendar** browsing with per-day entries and quick add.
- 📈 **Insights**: total entries, writing streak, weekly activity, mood breakdown.
- 🌓 Light / dark / system theme.
- 🔒 **Encrypted at rest** (SQLCipher) + optional **biometric app lock**.
- ☁️ Optional account with conflict-aware **cloud sync**, backup, export, and account deletion.
- 🎬 Smooth animations: hero mood transitions, staggered list reveal, animated save status,
  page/sheet transitions, skeleton loaders.

## Tech stack
**Mobile:** Flutter 3.44 · Dart 3.12 · Riverpod · Drift (SQLite + SQLCipher) · go_router ·
Dio · flutter_secure_storage · local_auth · table_calendar · intl.
**Backend:** Python 3.12+ · FastAPI · SQLAlchemy 2 · PostgreSQL · Alembic · Pydantic v2 ·
Argon2id · PyJWT · slowapi · pytest.

## Repository layout
```
YourJournal/
├── mobile/     # Flutter app (feature-first + Riverpod)
├── backend/    # FastAPI service (optional sync/backup)
├── docs/
├── PROJECT_ASSESSMENT.md
├── TECHNICAL_DECISIONS.md
├── SECURITY_AUDIT.md
├── API_DOCUMENTATION.md
└── README.md
```
The mobile app is organised feature-first: `core/` (theme, routing, network, storage,
widgets) and `features/<name>/{data,domain,application,presentation}`.

---

## Prerequisites
- Flutter SDK ≥ 3.44 (Dart ≥ 3.12)
- Python ≥ 3.12
- PostgreSQL ≥ 14 (for the backend in production; tests use SQLite)
- Android Studio / Xcode toolchains for device builds

---

## Mobile — setup & run
```bash
cd mobile
flutter pub get
dart run build_runner build          # generate Drift code (app_database.g.dart)

# Fully offline (no backend):
flutter run

# With cloud sync (point at your backend):
flutter run --dart-define=API_BASE_URL=https://api.yourjournal.app
```
`API_BASE_URL` is read at build time; leaving it empty disables all cloud features.

### Mobile checks
```bash
dart format .
flutter analyze
flutter test                                   # unit + widget tests
flutter test integration_test/app_test.dart    # requires a device/emulator
flutter build apk --debug
```

---

## Backend — setup & run
```bash
cd backend
python -m venv .venv
.venv/Scripts/activate            # Windows   (source .venv/bin/activate on macOS/Linux)
pip install -r requirements.txt

cp .env.example .env              # then edit
# generate a real secret:
python -c "import secrets; print(secrets.token_urlsafe(48))"
```

### Environment (`.env`)
Key settings (see [backend/.env.example](backend/.env.example)):
- `DATABASE_URL` — `postgresql+psycopg://user:pass@host:5432/yourjournal` in prod.
- `JWT_SECRET_KEY` — **required** in production (app refuses the dev default).
- `CORS_ORIGINS` — comma-separated exact origins.
- `ENVIRONMENT=production` disables debug, docs, and cleartext error detail.

### Database setup
```bash
alembic upgrade head              # creates tables (+ RLS policy on PostgreSQL)
```

### Run the API
```bash
uvicorn app.main:app --reload     # dev
# docs at http://localhost:8000/docs  (disabled when ENVIRONMENT=production)
```

### Backend checks
```bash
pytest                            # 35 tests: auth, journals, sync, security, uploads
pip install pip-audit && pip-audit   # dependency vulnerability audit
```

### Docker
```bash
cd backend
docker build -t yourjournal-api .
docker run --rm -p 8000:8000 --env-file .env yourjournal-api
```

---

## Testing summary
- **Backend:** 35 pytest tests — auth/session, journal CRUD, IDOR/access-control,
  injection, delta-sync + conflicts, secure uploads. All passing.
- **Mobile:** 19 unit/widget tests — mood/date utils, autosave/draft logic, search &
  filter derivation, journal card, home empty/list states, theming. All passing.
  Plus an integration test for the end-to-end offline flow (device required).

## Security
See [SECURITY_AUDIT.md](SECURITY_AUDIT.md) for the full 19-point checklist. Highlights:
encryption at rest (SQLCipher), Argon2id passwords, rotating refresh tokens, per-user
ownership + PostgreSQL RLS (IDOR-safe), rate limiting, strict validation, security headers,
and private signed-URL attachments.

## Production notes
- Terminate TLS at your gateway; the API emits HSTS in production and the app disallows
  cleartext traffic.
- Move rate-limit + refresh-token storage to Redis when running multiple instances.
- Run DB migrations as a one-off job; never auto-migrate from multiple replicas.

---

## License

MIT License — see LICENSE file.

> **Note:** This project was built for practice and learning purposes.
> If you'd like to use it, adapt it, or collaborate, feel free to reach out:
> **aayushr7777@gmail.com**


---

