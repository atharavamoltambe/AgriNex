# Beej2Bazaar

A farmer-first agricultural platform with a **FastAPI + Supabase** backend, a **Flutter mobile app (`mobile/`)**, and a **React web app (`frontend/`)**.

## Repository Structure

```text
Beej2Bazaar-1/
  backend/            FastAPI + Supabase API, migrations, and pytest suite
  frontend/           Existing React + TypeScript web frontend
  mobile/             Flutter (Dart) offline-first mobile app (EN / HI / MR)
  packages/
    api-client/       OpenAPI schema export (openapi.json) & TS client generator
    shared/           Shared constants across clients
  docs/               Architecture documentation
  .github/workflows/  CI pipeline (backend pytest/ruff, frontend build, Flutter test)
```

## 1. Setup the Database (Supabase)

Create a Supabase project and run the SQL scripts in `backend/migrations/` in numeric order (`001` through `006`) inside the Supabase SQL Editor. This provisions all tables, seed crops/schemes, private storage buckets (`soil-reports`, `disease-images`), and Row Level Security policies.

## 2. Run the Backend (`backend/`)

```bash
cd backend
python -m venv .venv
.\.venv\Scripts\activate      # Windows PowerShell
pip install -r requirements-dev.txt
copy .env.example .env        # Fill in SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY
uvicorn app.main:app --reload --port 8000
```

- Swagger UI: `http://localhost:8000/docs`
- OpenAPI spec: `http://localhost:8000/openapi.json`
- Run tests: `pytest -v`

> Note: `GEMINI_API_KEY` is optional. The backend boots cleanly without it and uses local deterministic explanations for recommendations and irrigation.

## 3. Run the Flutter Mobile App (`mobile/`)

Requires Flutter SDK (`>= 3.4`):

```bash
cd mobile
copy .env.example .env.dev
flutter pub get
flutter gen-l10n
flutter run --dart-define-from-file=.env.dev
```

Run tests & static analysis:
```bash
flutter analyze
flutter test
```

## 4. Run the Web Frontend (`frontend/`)

```bash
cd frontend
npm install
copy .env.example .env
npm run dev
```

## 5. Regenerate OpenAPI Contract

```bash
python packages/api-client/export_openapi.py
```
