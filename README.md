# Tiffin Service Module

Flutter app + FastAPI backend + PostgreSQL.

```
backend/    FastAPI app, SQL migration (migrations/001_init.sql), tests
frontend/   Flutter app (lib/ only; generate platform folders, see below)
```

## 1. Database (VPS)
Create a database and user, then apply the schema:
```
psql -h 103.176.85.173 -U postgres -c "CREATE USER tiffin_user WITH PASSWORD '<demo>'; CREATE DATABASE tiffin_db OWNER tiffin_user;"
psql -h 103.176.85.173 -U tiffin_user -d tiffin_db -f backend/migrations/001_init.sql
```

## 2. Backend
```
cd backend
python -m venv .venv && .venv\Scripts\activate      # Linux: source .venv/bin/activate
pip install -r requirements.txt
copy .env.example .env                               # edit DATABASE_URL and JWT_SECRET
uvicorn app.main:app --host 0.0.0.0 --port 8000
```
Docs: `http://<host>:8000/docs`. Tests (SQLite, no server needed): `pytest tests`.
Auth: `POST /auth/register`, `POST /auth/login` return a JWT; send `Authorization: Bearer <token>`.

## 3. Flutter
```
cd frontend
flutter create .            # generates android/ios/web/windows folders once
flutter pub get
flutter run --dart-define=API_BASE_URL=http://<host>:8000
```
