# FitGuard — CLAUDE SESSION STATE (read this FIRST, read ONLY this)

> **Purpose.** This file is the complete working context for the FitGuard effort so a
> *new* Claude session can resume **without re-scanning the repos**. If you are a fresh
> session: **read this file top-to-bottom and stop.** Do **not** re-explore the codebase,
> re-run `flutter doctor`, or re-derive the architecture — it's all captured below. Only
> open specific source files when you're about to *edit* them.
>
> **Keep this file alive.** After any meaningful action (a commit, a fix, a toolchain
> change, a finished setup step), update the relevant section **and** append a dated line
> to the **Session Log** at the bottom. This is the contract with future sessions.
>
> Last updated: **2026-06-24**
>
> **📁 This is now the consolidated monorepo `D:\fitguard-monorepo` — the single source of
> truth.** Path remap from this log's history: backend `cursor final proj\backend` →
> **`backend/`**; Flutter app `fitguard-team-latest\Frontend` → **`frontend/`**; AI
> `fitguard-team-latest\AI` → **`ai-plan-service/`**. All toolchain/emulator instructions
> below still apply — only the project root changed. **Build re-verified in the monorepo
> 2026-06-24:** backend `npm install` clean (express+mongoose), frontend `pub get` +
> `flutter analyze` = **0 errors**. The repo root has a `CLAUDE.md` (auto-loaded) for quick
> orientation; this file is the deep reference.

---

## 0. 🔴 MOST RECENT — on-device CV form-checking (2026-06-24) — full detail in §11

The user is testing the tracked-workout camera on a **real Android phone**. This session:
- **✅ Reps now COUNT.** Root cause was a backend **threshold-nesting** bug: `/exercises/cv-config`
  returns `{ key: { type, thresholds:{...} } }` but the screen passed the whole wrapper as
  thresholds → engine read `down_angle` etc. as **0** → rep state machine stuck "down" →
  zero reps on every exercise. Fixed in `getCvConfig()` (unwraps `.thresholds`). User confirmed.
- **✅ Detection** hardened (NV21 + **YUV420** handling), **✅ landmark/skeleton overlay** +
  framing guide, **✅ video-upload tester** (🎬 in the app bar), **✅ Home/Settings overflow
  fixes** — all compile-clean.
- **🟡 OPEN: front/back camera switch** still failing on-device ("stuck on back"). Made robust
  + added an on-screen **"Front camera/Back camera" label** to diagnose; **awaiting the user's
  report of what the label does when they tap flip.**
- **⚠️ Nothing is committed yet** (user testing first). **The emulator camera is broken** — test
  CV on a real phone or via the video tester.

---

## 1. TL;DR — where things stand & the next action

- **The Flutter app COMPILES.** `flutter analyze` → **0 errors** (only 11 cosmetic lint
  warnings). The data layer that had been lost to `.gitignore` has been **reconstructed
  and verified**.
- **Current goal:** actually *run* the app to verify it live. User is on **Windows with
  only an iPhone**, so the only option is an **Android emulator on the PC** (this app's
  pose-detection plugin can't run on web or Windows desktop).
- **✅ THE APP RUNS & TALKS TO THE LIVE BACKEND.** `flutter run` built, installed, and
  launched FitGuard on the emulator (`emulator-5554`, process `com.example.fit_guard_app`).
  Login screen renders correctly. Drove a test login via `adb input`; logcat confirmed the
  full round-trip: `API POST https://fitguard-api.fly.dev/api/auth/login` →
  `status=401 {error:{code:INVALID_CREDENTIALS, message:Invalid email or password}}`,
  parsed and handled gracefully. **Reconstruction verified at runtime against the live API.**
- **Possible next steps:** (a) real register/login flow (needs a real email + verification
  click) to test onboarding → AI plan rendering; (b) clean up the 11 cosmetic lint
  warnings; (c) push branch `fix/flutter-data-layer` if the user wants. Camera/CV still
  needs a physical Android phone to truly test.
- **Caveat the user already knows:** an emulator's camera is a synthetic image, so the
  **live CV form-checker won't detect a real body** — everything else (auth, onboarding,
  the real AI plan from the backend, coaches, progress, etc.) is fully testable on it.
  True camera testing needs a physical Android phone.

---

## 2. The two locations (don't confuse them)

| Path | What it is |
|------|-----------|
| `D:\cursor final proj` | **This session's workspace** + the `docs/` (specs, handoff, this file). It's a git repo. The primary working directory of the Claude session. |
| `D:\fitguard-team-latest` | **The FitGuard team monorepo** (the actual code being fixed). `Frontend\` = the Flutter app (`fit_guard_app`); also contains the Node backend + AI plan service. All app fixes happen here. |

When the task is about *app code*, work in `D:\fitguard-team-latest\Frontend`.
When the task is about *notes/specs/handoff*, work in `D:\cursor final proj\docs`.

---

## 3. What FitGuard is (one paragraph)

An AI fitness-coaching mobile app. Three parts, all **final/deployed**:
1. **Backend** (Node/Express) — the single source of truth. Live at
   `https://fitguard-api.fly.dev/api` (Swagger: `/api-docs`, OpenAPI: `/openapi.json`).
2. **AI plan service** — generates structured workout + nutrition plans on onboarding.
3. **On-device CV form-checker** — Dart pose-detection engine that counts reps & mistakes
   on the phone (lives in the Flutter app under `lib/Core/form_checking/`).

The **Flutter app** is the client being finished/verified here.

---

## 4. Architecture & golden rules (do not violate)

- **The deployed backend wins** over any old code or doc. Base URL is
  `https://fitguard-api.fly.dev/api`.
- **Auth:** login returns `accessToken` + `refreshToken` (not a single `token`). On 401 →
  `POST /auth/refresh` once, retry. Register takes `{ email, password }` only; the profile
  is a separate `POST /users/me/onboarding` (must include `disclaimerAccepted: true`).
- **Onboarding auto-generates the AI plan** — then `GET /plans/me`. Plans are structured
  objects (`workout.weeklySchedule[]`, `nutrition.{dailyCalories,protein_g,...}`), not
  string arrays.
- **Workout sessions identify exercises by `trackedKey`** (e.g. `"bodyweight_squat"`),
  never a DB id. The app sends raw `efforts` (reps + mistakes); **the app NEVER computes
  accuracy or injury-risk — the backend returns those.**
- **Reviews & transformations are separate calls** from the coach profile.
- The on-device camera engine is **already built** — use it, don't rebuild/mock it.
- Full build spec lives in `docs/handoff/FLUTTER-MASTER-BRIEF.md` (that file is the
  "give-to-a-coding-agent" brief; THIS file is the session-state handoff). The
  architecture rationale (single system-of-record, on-device CV migration) is also in the
  auto-loaded memory files.

---

## 5. The data-layer reconstruction (this session's core work)

**Problem:** `.gitignore` had a rule that excluded the app's data layer, so it was lost
from the repo. Reconstructed from the API contract + how the screens call it.

**Branch:** `fix/flutter-data-layer` (in `D:\fitguard-team-latest`, **unpushed**).

**Commits:**
- `d011098` — *restore gitignored data layer + make app build/run*: removed the bad
  `.gitignore` line; **created** `lib/features/fitguard/data/fitguard_repository.dart`
  (~288 lines) and `lib/features/fitguard/models/fitguard_models.dart` (433 lines); added
  an AndroidManifest permission line; tweaked `home_screen.dart`; **deleted** 3 dead/old
  screens (`chatbot_screen.dart`, `nearby gym/nearby_gym.dart`,
  `workouts/live_workout_screen.dart`).
- `2b3a5b3` — added coach `addTransformation` / `deleteTransformation` to the repository
  (POST/DELETE `/coaches/me/transformations`); found by `flutter analyze`.

**Key reconstructed files (in `Frontend\lib\features\fitguard\`):**
- `data/fitguard_repository.dart` — central API client. Singleton `FitGuardRepository.instance`;
  thin `_api.get/post/delete` + `_ensure(...)`; one method per backend endpoint. Endpoint
  paths live in an `ApiEndpoints` class (e.g. `myCoachTransformations = 'coaches/me/transformations'`).
- `models/fitguard_models.dart` — the typed models for plans, sessions, coaches, etc.

**Verification:** `flutter analyze --no-pub` → **0 errors, 1 warning, 10 info**. The
warning/infos are cosmetic (`withOpacity` deprecations, `curly_braces_in_flow_control`,
one nullable-return validator) and **do not block build/run**.

---

## 6. Toolchain & environment (so you never re-probe)

| Thing | Value |
|-------|-------|
| **Flutter** | **3.44.3 stable** at `D:\flutter`. **NOT on PATH** — always call `D:\flutter\bin\flutter.bat`. |
| **Dart** | 3.12.2 (satisfies the app's `sdk: ^3.9.2`). |
| **PUB_CACHE** | `D:\pub-cache` — **always `$env:PUB_CACHE="D:\pub-cache"` before pub/analyze/run** (keeps packages off the small C:). |
| **Android SDK** | **MOVED to `D:\Android\sdk`** (was on C:; C: kept filling up and lagging the PC). Has cmdline-tools, platform-tools, emulator 36.6, `platforms;android-35`+`36.1`, build-tools, system image `android-35;google_apis;x86_64`, NDK 28.2, accepted licenses. |
| **AVD / emulator data** | **`D:\Android\.android\avd`** (AVD `fitguard`). `.android` moved off C: too. |
| **Gradle cache** | **`D:\Android\gradle`** (`GRADLE_USER_HOME`). Moved off C: — this is what filled C: during the first build. |
| **JDK** | Microsoft **OpenJDK 17** at `D:\androidsetup\jdk17-x\jdk-17.0.19+10` (Flutter didn't detect Android Studio's JDK). Already set via `flutter config --jdk-dir`. |
| **Persistent env (setx, applies to new shells)** | `ANDROID_HOME`/`ANDROID_SDK_ROOT`=`D:\Android\sdk`, `ANDROID_USER_HOME`=`D:\Android\.android`, `ANDROID_AVD_HOME`=`D:\Android\.android\avd`, `GRADLE_USER_HOME`=`D:\Android\gradle`, `PUB_CACHE`=`D:\pub-cache`. |
| **Android Studio** | User installed it on D: (not registry-detected; not required — JDK 17 provided directly). |
| **Disk** | Keep heavy Android/Gradle/emulator data on **D:** (60+ GB). **Never let it pile onto C:** — a full C: lags the whole PC. |
| **Hardware accel** | CPU virtualization ON; a hypervisor is already running → emulator HW accel should work without BIOS/admin reboot. Use an **x86_64** system image. |
| **Connected devices** | Windows desktop, Chrome, Edge (web). None can run this app (mlkit has no web/Windows impl) → emulator/real Android required. |

**Backend:** live at `https://fitguard-api.fly.dev/api` (may be asleep; first call wakes it).

---

## 7. Running the app — state & remaining steps

**Why an emulator:** Windows + iPhone-only, and the pose-detection plugin can't target web
or Windows desktop. Confirmed.

**Remaining setup (in order):**
1. Extract JDK 17 (`D:\androidsetup\jdk17.zip` → `D:\jdk17`); `flutter config --jdk-dir D:\jdk17\<jdk-folder>`.
2. Extract cmdline-tools (`D:\androidsetup\cmdtools.zip`) into
   `C:\Users\hustl\AppData\Local\Android\sdk\cmdline-tools\latest` (the zip's inner
   `cmdline-tools\` contents go under `\latest\`).
3. Accept licenses: `sdkmanager --licenses` (pipe `y`), or `flutter doctor --android-licenses`.
4. Install a system image (pick one available, x86_64, e.g.
   `system-images;android-35;google_apis;x86_64` + matching `platforms;android-35` if
   needed). Use `sdkmanager --list` to confirm the exact id.
5. Create an AVD: `avdmanager create avd -n fitguard -k "<system-image-id>" -d pixel_7`.
   To keep AVD runtime data off C:, set `ANDROID_AVD_HOME=D:\Android\avd` first.
6. **Enable Windows Developer Mode** (needed for Flutter plugin symlinks) — user toggles it
   at Settings → System → For developers → Developer Mode ON (open via
   `start ms-settings:developers`). This is the one manual user step.
7. Launch: `flutter emulators --launch fitguard` (or `emulator -avd fitguard`), then in
   `Frontend\`: `flutter run`. **First Gradle build is slow** (downloads Gradle + deps,
   ~10-20 min) — this is normal, not a hang.

**Env to set in each shell** (also set persistently via `setx`, but set them explicitly to be safe):
```powershell
$env:PUB_CACHE="D:\pub-cache"
$env:ANDROID_HOME="D:\Android\sdk"; $env:ANDROID_SDK_ROOT="D:\Android\sdk"
$env:ANDROID_USER_HOME="D:\Android\.android"; $env:ANDROID_AVD_HOME="D:\Android\.android\avd"
$env:GRADLE_USER_HOME="D:\Android\gradle"
```

---

## 8. Known issues / caveats

- **Emulator camera ≠ real camera** — the CV form-checker opens but won't detect a real
  body on an emulator. Real CV verification needs a physical Android phone (lighter setup
  than the emulator, and tests everything).
- **11 cosmetic lint findings** remain (deprecated `withOpacity`/`activeColor`, a
  `curly_braces` style nit, one `body_might_complete_normally_nullable` validator). None
  block build/run; clean up only if polishing.
- Branch `fix/flutter-data-layer` is **unpushed**. Don't push without the user asking.
- Flutter & the SDK are **not on PATH**; always use full paths / set env vars.

---

## 9. Session log (append-only, newest at bottom)

- **2026-06-23** — Confirmed app compiles: `flutter analyze` 0 errors after reconstructing
  the data layer (`fitguard_repository.dart`, `fitguard_models.dart`) on branch
  `fix/flutter-data-layer`. Added `addTransformation`/`deleteTransformation` (commit
  `2b3a5b3`) for the 2 errors analyze caught.
- **2026-06-23** — Installed Flutter 3.44.3 to `D:\flutter`; `pub get` OK (PUB_CACHE on D:).
- **2026-06-23** — Probed toolchain: Android SDK present on C: (platform-tools, emulator,
  platform 36.1, build-tools) but missing cmdline-tools/system-image/licenses. Downloaded
  JDK 17 + cmdline-tools to `D:\androidsetup`. User installed Android Studio on D: and
  freed disk (C: ~16 GB, D: ~64 GB free).
- **2026-06-23** — Wrote this handoff file (`docs/handoff/SESSION-STATE.md`).
- **2026-06-23** — Emulator bring-up progress: extracted JDK 17 →
  `D:\androidsetup\jdk17-x\jdk-17.0.19+10` (`flutter config --jdk-dir` set); re-downloaded
  cmdline-tools (first download was truncated/corrupt — 67 MB, 0 entries; valid one is
  146 MB) → installed to `…\sdk\cmdline-tools\latest`; `flutter config --android-sdk` set;
  **accepted all SDK licenses**; started downloading `system-images;android-35;google_apis;x86_64`
  + `platforms;android-35` (in progress). **Developer Mode is OFF** and needs the user to
  toggle it (admin) — opened `ms-settings:developers`.
- **2026-06-23** — System image + `platforms;android-35` installed. User enabled
  **Developer Mode** (verified ON). Created AVD **`fitguard`**
  (`avdmanager create avd -n fitguard -k "system-images;android-35;google_apis;x86_64" -d pixel_7`),
  booted it (`emulator-5554`, `emulator.exe -avd fitguard -gpu auto`). Started
  `flutter run -d emulator-5554` in `Frontend\` — first Gradle build in progress.
- **2026-06-23** — First `flutter run` **failed: C: ran out of disk** ("not enough space")
  while installing Build-Tools 35 — the NDK (2.1 GB), emulator data (2.6 GB), and Gradle
  cache (2.6 GB) had filled C: (down to 0.04 GB free → PC lags). **Per user, moved the
  ENTIRE Android toolchain to D:** via `robocopy /MOVE`: SDK → `D:\Android\sdk`,
  `.android`/AVD → `D:\Android\.android`, `.gradle` → `D:\Android\gradle`. Reclaimed ~15 GB
  on C: (now 15 GB free). Fixed the AVD's `fitguard.ini` `path=` to the D: location; set all
  env vars persistently (setx) to D:; `flutter config --android-sdk D:\Android\sdk`.
  Cold-booted the emulator from D: (`-no-snapshot-load`) — boots fine. Re-running
  `flutter run` (Gradle cache now on D:, so the disk wall is gone).
- **2026-06-23** — First D: build attempt failed on a **transient network blip** (Gradle
  couldn't fetch `aapt2:8.9.1` mid-build). Flutter auto-retried; the retry **succeeded**
  (~most deps already cached on D:). **App built, installed, and launched** — login screen
  renders correctly. Milestone: app verified running at runtime. ⚠️ Builds are slow on this
  machine/network (~20 min cold); the Gradle cache on D: makes rebuilds much faster.
- **2026-06-23** — Verified the live backend path: drove a fake login through the emulator
  UI (`adb shell input tap/text`); logcat showed `API POST .../api/auth/login` →
  `401 INVALID_CREDENTIALS`. End-to-end data layer confirmed working. **App + backend
  integration fully verified.** Emulator + `flutter run` left running/attached.
- **2026-06-24** — **Full real-account E2E tour completed.** Created a real account via a
  disposable mailbox (mail.tm API): registered → received & extracted the verify token from
  the email → `GET /auth/verify-email` (verified) → `POST /users/me/onboarding`
  (name Mostafa, goal Muscle Building, limitation **Knee**) → `POST /users/me/ai-plan`
  (plan generated; AI Space was cold so backend used `deterministic-fallback` model — still
  a full plan). Logged into the **app UI** with that account and toured every screen, all
  populated with live backend data: **Home** (profile + today's plan + 3031 kcal macros +
  progress), **Nutrition** (meal plan, surplus note), **Workouts** (4-day plan, *"Adjusted
  for limitations: Knee"* — Lower days reduced to 0 exercises), **workout detail** (Bicep
  Curl, Hammer Curl, Push-Up, Chest Press, Lat Pulldown — 3×10-12 tracked), and the **CV
  form-checker** (`1/5 Bicep Curl`, 0 correct/0 errors, "Position your full body inside the
  camera"). Test account: `fg631548@web-library.net` / `FitGuard!2026x` (creds in
  `D:\androidsetup\acct.json`; temp mailbox is ephemeral).
- **⚠️ Emulator stability:** with a visible window + `-gpu auto`, the emulator **crashed**
  mid-session (`UpdateLayeredWindowIndirect failed … device not functioning` → exit 5; host
  GPU/window issue). **Workaround that's stable: run headless + software GPU:**
  `emulator.exe -avd fitguard -no-window -gpu swiftshader_indirect -no-snapshot-load -no-audio`
  (slower/sluggish — expect an initial "System UI isn't responding"; tap **Wait** and give it
  time). Cold boot preserves the installed app, so just relaunch it with
  `adb shell monkey -p com.example.fit_guard_app -c android.intent.category.LAUNCHER 1` (no
  rebuild needed). Login tokens persist in the app, so it auto-resumes the session.
- **Next when resuming:** everything works. To relaunch: set D: env vars (§10), boot the
  emulator headless (command above), wait, then launch the app via monkey (above). Drive UI
  via `adb shell input tap X Y` / `input text`; dismiss the keyboard by tapping empty space
  (NOT `keyevent 4` BACK — that restarts the app). Screenshot via
  `adb shell screencap -p /sdcard/s.png` + `adb pull` + Read the PNG. Bottom-nav tap x's
  (y≈2320): Home 108, Workouts 324, Nutrition 540, Settings 756, Profile 972.
- **2026-06-24 — NEW CONSOLIDATED MONOREPO at `D:\fitguard-monorepo`.** Per the user (backend
  dev + team lead): the team's GitHub is abandoned, **this device is the source of truth**.
  Built by COPY (originals intact as backup). Layout: `backend/` (from `cursor final proj\backend`),
  `frontend/` (from `fitguard-team-latest\Frontend`), `ai-plan-service/` (from
  `fitguard-team-latest\AI`, Streamlit dashboards/pages/recordings dropped), `docs/` (spec
  00–08 + handoff). Added root `README.md`, unified `.gitignore`, `ai-plan-service/.env.example`.
  Each service has its real `.env` (gitignored) + `.env.example`. **No git init yet** (user
  will do it). ⚠️ `ai-plan-service/` still carries legacy code (stateful FastAPI CRUD +
  Postgres + WebRTC from old server-side CV); keepers are `services/` (plan-gen) +
  `exercises/`/`configs/` (CV) — trimming legacy needs a Python env to verify imports.
- **Going forward `D:\fitguard-monorepo` is the intended home** but is NOT yet build-verified
  there (copies are faithful; `npm install`/`flutter pub get`/`pip install` not re-run in the
  new location). The running/verified app today still lives at `fitguard-team-latest\Frontend`.

---

## 10. Key commands cheat-sheet

```powershell
# always first:
$env:PUB_CACHE="D:\pub-cache"; $env:ANDROID_HOME="D:\Android\sdk"; $env:ANDROID_SDK_ROOT="D:\Android\sdk"; $env:ANDROID_USER_HOME="D:\Android\.android"; $env:ANDROID_AVD_HOME="D:\Android\.android\avd"; $env:GRADLE_USER_HOME="D:\Android\gradle"
# NOTE: flutter/adb/emulator are now ON PATH (setx), so you can also just type them.
$FL="D:\flutter\bin\flutter.bat"; $EMU="D:\Android\sdk\emulator\emulator.exe"
# boot emulator headless+stable (windowed -gpu auto CRASHES on this PC):
# & $EMU -avd fitguard -gpu swiftshader_indirect -no-snapshot-load -no-audio

# in the app (MONOREPO is the source of truth now):
cd "D:\fitguard-monorepo\frontend"
& $FL pub get
& $FL analyze --no-pub                       # expect 0 errors
& $FL test test/cv_rep_counting_test.dart    # CV engine regression (counts 3 reps)
& $FL run                                    # build & run (first build slow; Dart-only after = fast)
```

To launch the app on the emulator without a rebuild:
`adb shell monkey -p com.example.fit_guard_app -c android.intent.category.LAUNCHER 1`

---

## 11. On-device CV form-checking — 2026-06-24 session (all in `frontend/`)

The user tested the tracked-workout camera on a **real Android phone**. Several fixes landed;
everything compiles (`flutter analyze` = 0 errors). **NONE COMMITTED YET** (user verifying first).

### Root causes found & fixed
1. **Reps never counted — THE bug (fixed, user-confirmed).** `GET /exercises/cv-config` returns
   `{ trackedKey: { type, thresholds: { down_angle, up_angle, … } } }`. The tracked screen passed
   the whole `{type, thresholds}` object as the engine's thresholds, so the processor's
   `thresholds.getDouble('down_angle')` found nothing → defaulted to **0**. With `down_angle = 0`
   every frame reads as "down (s1)" → the rep state machine never peaks → **zero reps on every
   exercise**. Fix: `getCvConfig()` in `features/fitguard/data/fitguard_repository.dart` now
   **unwraps `.thresholds`** per exercise.
2. **Detection silently failed on many devices.** `Core/form_checking/services/pose_detector_service.dart`
   only accepted a single-plane NV21 image and returned `null` for 3-plane **YUV420** (which lots
   of Androids deliver). Fix: build the NV21 buffer ourselves, handling both layouts. (Also added
   `detectPoseFromImageFile` for the video tester.)
3. **Overlay coordinates** were normalized by raw (rotated) dims → distorted. Fix: normalize by the
   **upright** dims (swap for rotation 90/270) and pass matching upright dims into the engine in
   `_processFrame`. NOTE: for the rep *angles* this was a red herring — the normalize→denormalize
   round-trip cancels — but it's needed for a correct **overlay**.

### Built this session
- **Skeleton/landmark overlay + framing guide** — `presentation/screens/workouts/pose_overlay_painter.dart`,
  drawn over the camera and the video tester (confirmed rendering).
- **Video-upload tester** — `presentation/screens/workouts/video_tester_screen.dart`. Reachable via
  the **🎬 app-bar icon** on the tracked screen. Pick a video → samples frames ~8 fps (`video_thumbnail`)
  → runs the SAME pose pipeline → overlay + rep counts. **No rotation bug + uses engine defaults**, so
  it's the cleanest rep-logic test (works on the emulator with a real video). Added deps:
  `video_thumbnail`, `path_provider`.
- **Front/back camera switch** — `switchCamera()` in `on_device_form_tracking.dart` + a flip button on
  the preview (top-right) and an app-bar icon. **🟡 STILL BROKEN per user ("stuck on back").** Made
  robust (dedicated `_switching` flag, caches the camera list, verifies the target lens exists,
  restores on failure) and added a live **"Front camera / Back camera" label** (top-left of preview)
  to diagnose. **Awaiting the user's report of what the label does on tap** (label flips but picture
  doesn't = preview-rebuild issue; label stays = device exposes no usable front camera). Default lens
  is now **back**.
- **UI overflow fixes** (user-reported) — Home "Explore FitGuard" grid `childAspectRatio 1.18 → 1.02`
  + clamped `FeatureCard` title in `shared/app_ui.dart`; Settings "Privacy"→end: `_tappableTile` now
  **stacks** title/subtitle so long descriptions wrap instead of overflowing. Compile-verified;
  couldn't visually confirm (overflow is font-scale-dependent; didn't reproduce on the emulator at
  scale 1.0, and the emulator bogged down).

### Proof the rep engine is correct
`test/cv_rep_counting_test.dart` feeds a synthetic clean curl → **counts 3 reps**. So the state
machine was never the problem; every bug was in the data feeding it. Run:
`flutter test test/cv_rep_counting_test.dart`.

### Must-know for the next session
- **The emulator's camera is broken** (CameraX "No available camera", blank preview) — you CANNOT
  test the live CV on the emulator. Use a **real Android phone** or the **video tester**.
- Rebuilds are **Dart-only & fast** now (no further native-dep changes).
- Files touched: `Core/form_checking/services/pose_detector_service.dart`,
  `Core/form_checking/form_checking_manager.dart`,
  `features/fitguard/data/fitguard_repository.dart`,
  `presentation/screens/workouts/{on_device_form_tracking,tracked_workout_screen,video_tester_screen,
  pose_overlay_painter}.dart`, `presentation/screens/home/home_screen.dart`, `shared/app_ui.dart`,
  `presentation/screens/settings/settings_screen.dart`, `pubspec.yaml`, `test/cv_rep_counting_test.dart`.
- **Not committed** — once the camera flip is confirmed, commit the whole batch.
- Verified+onboarded test account: `fg631548@web-library.net` / `FitGuard!2026x`.
- **Immediate next step:** user is rebuilding to test the robust camera flip + the on-screen label;
  finish that fix based on what the label reports, then commit.
