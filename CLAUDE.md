# FitGuard — Claude Code project guide

> ## ⚠️ READ THIS FIRST, EVERY SESSION
> This file is auto-loaded. **Before exploring the codebase, read
> [`docs/handoff/SESSION-STATE.md`](docs/handoff/SESSION-STATE.md)** — it has the full
> working context (toolchain paths, what's verified, emulator setup, current state, test
> account). Between this file and that one, you already have what you need.
>
> **Do NOT re-scan or re-read the whole repo to "understand it."** That wastes the user's
> tokens — it's the exact thing these files exist to prevent. Only open a specific source
> file when you're about to edit it. Trust the two handoff files; verify a detail against
> code only when you're about to act on it.

## What this is
FitGuard — AI fitness-coaching app; differentiator = **cumulative injury-risk** from repeated
bad exercise form. This is the **consolidated monorepo and the single source of truth** (the
team's GitHub is abandoned). Owner: Mostafa (backend + team lead).

## Layout
| Folder | What | Stack |
|--------|------|-------|
| `backend/` | API + system of record (auth, plans, workouts, progress, coaches, media) | Node · Express · MongoDB · deployed on Fly.io |
| `frontend/` | Mobile app + on-device CV (`lib/Core/form_checking`) | Flutter / Dart |
| `ai-plan-service/` | Stateless plan generator + CV rep processors | Python · FastAPI · Groq |
| `docs/` | Spec `00`–`08`, API contract, handoff | Markdown |

See `README.md` for architecture and the generic (fresh-clone) setup. Architecture rule:
the phone sends **raw rep/mistake events**; the **backend owns all scoring** (accuracy,
injury risk); the AI service is **stateless** with a deterministic fallback.

## Toolchain ON THIS MACHINE (the team lead's PC — not on PATH; elsewhere see README)
- **Flutter 3.44.3** → `D:\flutter\bin\flutter.bat` (Dart 3.12.2). Not on PATH — use the full path.
- **`PUB_CACHE=D:\pub-cache`** — set it in every shell before pub/analyze/run.
- **Android SDK** `D:\Android\sdk` · **JDK 17** `D:\androidsetup\jdk17-x\jdk-17.0.19+10`
  (Flutter already configured via `flutter config`).
- Env for Android work: `ANDROID_HOME`/`ANDROID_SDK_ROOT=D:\Android\sdk`,
  `ANDROID_USER_HOME=D:\Android\.android`, `ANDROID_AVD_HOME=D:\Android\.android\avd`,
  `GRADLE_USER_HOME=D:\Android\gradle`. (Kept on D: on purpose — a full C: lags this PC.)
- Backend: Node ≥18 + npm. AI service: Python + FastAPI.

## Run (in the monorepo)
```powershell
# backend
cd backend; npm install; npm run dev            # http://localhost:3001  (Swagger /api-docs)
# frontend  (emulator details + headless workaround in SESSION-STATE.md)
$env:PUB_CACHE="D:\pub-cache"; cd frontend; & "D:\flutter\bin\flutter.bat" pub get; & "D:\flutter\bin\flutter.bat" run
# ai-plan-service
cd ai-plan-service; pip install -r requirements.txt; uvicorn backend.app.main:app --reload
```

## Status (verified 2026-06-24)
- ✅ Backend deployed (Fly.io); `npm install` clean in this monorepo.
- ✅ Frontend `pub get` OK, `flutter analyze` = **0 errors** (11 cosmetic warnings); verified
  end-to-end on an Android emulator against the live backend (auth → onboarding → AI plan →
  nutrition → workouts → CV screen).
- ✅ **On-device CV form-checking: reps COUNT, camera FLIP works** (user-confirmed on a real
  Xiaomi). Detection (NV21/YUV420) + landmark overlay + video tester (🎬) done. Flip lives in
  the **app bar** of BOTH camera screens. Preview no longer resizes on movement
  (`lockCaptureOrientation(portraitUp)`).
- ✅ **Nutrition = real meals.** The hosted AI (`khaledk5-fitguard-ai.hf.space`) returns
  `daily_target`+`weekly_plan` with **exact-grams recipes**; the backend now maps it
  (`planService.normalizeAiNutrition`) and the app shows today's meals (grams + macros, EN+AR).
  **A plan must be regenerated** to pick it up — Nutrition screen has a **Regenerate** (↻) button.
- ✅ **New green app icon** (shield+dumbbell, matches the green palette) + a **branded green
  splash** (`fitguard_mark.svg`). The old purple `fitguard_icon.svg` was off-brand.
- ⚠️ **Not committed yet** (git not initialized). Full detail in **SESSION-STATE §11–§12**.

## Gotchas / conventions
- Flutter / `adb` / `emulator` are **now on PATH** (persisted via setx) — you can type them
  directly, or use full paths. `PUB_CACHE` + `ANDROID_*` + `GRADLE_USER_HOME` are persisted to D:.
- **Emulator camera is BROKEN** (CameraX "No available camera", blank preview) — you canNOT
  test the live CV/camera on the emulator. Use a **real Android phone** or the in-app **video
  tester (🎬)**.
- **Android builds: keep the Gradle heap small.** This PC has only ~14 GB RAM. The Flutter
  template's default `org.gradle.jvmargs=-Xmx4G` made `flutter build apk` **thrash for 40+ min
  with 0 output** (free RAM hit ~1.9 GB → constant swap). Capped to **`-Xmx2G`** in
  `frontend/android/gradle.properties` → clean APK build in **~4.7 min**. Don't raise it back.
  Close Brave/Chrome (multi-GB) before building if RAM is tight.
- **Emulator:** run **headless + software GPU** for stability (`-no-window
  -gpu swiftshader_indirect`); the windowed `-gpu auto` crashed. Full command in SESSION-STATE.
- **TWO camera screens** (this cost 6 wrong-screen fixes): `exercise_detail_screen.dart`
  ("**Start Camera Coach**", per-exercise — the one users actually open) and
  `tracked_workout_screen.dart` (whole-day "Start tracked workout"). Both share
  `OnDeviceFormTrackingController`. Change camera UI in BOTH.
- **Nutrition only updates on plan regeneration** — existing plans store the old nutrition.
  Regen endpoint `POST /api/users/me/ai-plan` (or Profile→Save, or the Nutrition ↻ button).
  Backend deploy: `cd backend && fly deploy` (app `fitguard-api`; user is fly-authed).
- **Rasterize SVG→PNG with headless Chrome** (no magick/inkscape/sharp here):
  `chrome --headless=new --default-background-color=00000000 --screenshot=out.png
  --window-size=1024,1024 file:///…/wrapper.html`. App icons via `flutter_launcher_icons`
  (`dart run flutter_launcher_icons`); source PNG is `assets/icon/app_icon.png`.
- **`assets/` does NOT recurse** — subfolders need their own pubspec line (e.g. `assets/icon/`),
  or runtime `*.asset()` loads throw.
- **Never commit a real `.env`** (all gitignored). Each service ships a `.env.example`.
- `ai-plan-service/` still has **legacy code** (stateful FastAPI CRUD + Postgres + WebRTC)
  to trim — keepers are `services/` + `exercises/` + `configs/`. See README.
- Not git-initialized yet (the user will do it). Don't `git init`/push unless asked.

## Full detail → `docs/handoff/SESSION-STATE.md`
Session history, the emulator bring-up saga, disk layout, the verified test account, and the
exact commands. Read it at session start instead of re-deriving everything.
