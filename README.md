# FitGuard

AI-powered fitness coaching app whose differentiator is **cumulative injury-risk
detection** from repeated bad exercise form. On-device computer vision counts reps and
flags form mistakes; the backend turns those raw events into accuracy and injury-risk
scores over time; an AI service generates personalized workout & nutrition plans.

This monorepo is the **single source of truth** for FitGuard.

## Architecture

```
   ┌──────────────┐    raw reps + mistakes      ┌──────────────────────────┐
   │  Frontend    │ ──────────────────────────▶ │  Backend                 │
   │  (Flutter)   │                             │  (system of record)      │
   │  on-device   │ ◀────────────────────────── │  Express + MongoDB       │
   │  CV engine   │   plans · scores · risk      └────────────┬─────────────┘
   └──────────────┘                                           │ generate plan
                                                              ▼
                                                 ┌──────────────────────────┐
                                                 │  AI plan service         │
                                                 │  (FastAPI, stateless)    │
                                                 └──────────────────────────┘
```

**Key architecture decisions** (Mostafa = backend + team lead):

1. **Single system of record = the Express + MongoDB backend.** All persistence lives here.
2. **CV runs on-device** (Dart + MediaPipe pose). The phone posts raw rep/mistake events; it
   never computes scores.
3. **The backend owns all derived scoring** (accuracy, injury risk) — clients submit raw
   events only. This closes the "client grades itself" trust hole.
4. **The AI plan service is stateless** — given a profile it returns a plan; the backend
   persists it. A deterministic fallback runs when the service is unavailable.

## Repository layout

| Folder | What it is | Stack |
|--------|-----------|-------|
| [`backend/`](backend/) | API + system of record: auth, users, plans, workouts, progress, coaches, notifications, media. | Node · Express · MongoDB · deployed on Fly.io |
| [`frontend/`](frontend/) | Mobile app + on-device CV form-checker (`lib/Core/form_checking`). | Flutter / Dart |
| [`ai-plan-service/`](ai-plan-service/) | Stateless workout/nutrition plan generator + the CV rep-counting processors the on-device engine was ported from. | Python · FastAPI · MediaPipe · Groq |
| [`docs/`](docs/) | Architecture spec (`00`–`08`), API contract, and handoff notes. | Markdown |

## Running each part

> 📱 **Launching the app on an emulator or a physical phone?** See
> **[docs/RUNNING.md](docs/RUNNING.md)** for step-by-step instructions.

### Backend — `backend/`
```bash
cd backend
cp .env.example .env        # fill in MONGODB_URI, JWT_SECRET, admin creds, etc.
npm install
npm run seed                # creates/updates the admin account
npm run dev                 # http://localhost:3001  (Swagger at /api-docs)
```

### Frontend — `frontend/` (Flutter)
```bash
cd frontend
cp .env.example .env        # set FITGUARD_AI_BASE_URL, etc.
flutter pub get
flutter run                 # needs an Android emulator or a physical device
```
> Verified running end-to-end on an Android emulator (Android 15) against the live backend
> — auth, onboarding, AI plan, nutrition, and the workout list all render real data. The
> on-device CV screen is wired (rep counters + live feedback); true pose detection needs a
> physical Android phone.

### AI plan service — `ai-plan-service/`
```bash
cd ai-plan-service
cp .env.example .env        # set GROQ_API_KEY and SERVICE_KEY (must match backend AI_SERVICE_KEY)
python -m venv .venv && . .venv/Scripts/activate   # (Windows: .venv\Scripts\activate)
pip install -r requirements.txt
uvicorn backend.app.main:app --reload
```
> Optional for local dev: when the backend's `AI_SERVICE_URL` is unset, plan generation
> uses a built-in deterministic fallback, so the app works without this service running.

## Environment & secrets

Every service keeps a **git-ignored real `.env`** (already in place so things run) plus a
committed **`.env.example`** template. **Never commit a real `.env`.** The backend's
`AI_SERVICE_KEY` must equal the AI service's `SERVICE_KEY`.

## Status

- ✅ **Backend** deployed (Fly.io) and serving the live API.
- ✅ **Frontend** builds, runs, and is verified end-to-end against the live backend.
- ✅ **On-device CV** screen wired (rep/error counters + live feedback); needs a real phone
  for true pose detection.
- ⚠️ **`ai-plan-service/` carries legacy code** — a stateful FastAPI CRUD layer (`backend/app`
  with Postgres `db/`+`models/`) and WebRTC streaming deps from the retired *server-side* CV.
  The **keepers** are the stateless plan generator (`services/`) and the CV rep processors
  (`exercises/`, `configs/exercise_config.py`). Trimming the legacy parts is a recommended
  follow-up (needs a Python env to verify imports before deleting).

Full spec and design notes live in [`docs/`](docs/).
