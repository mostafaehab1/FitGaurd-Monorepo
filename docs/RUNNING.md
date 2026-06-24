# Running FitGuard

How to launch the app on an Android **emulator** and on a **physical phone**.

> **On the team lead's dev machine** the Flutter + Android toolchain is already on `PATH`, so
> `flutter`, `adb`, and `emulator` work by name. On a **fresh clone elsewhere**, install
> Flutter and the Android SDK first (see the main [README](../README.md)); the same commands
> then apply. If the tools aren't on PATH, call them by full path
> (e.g. `D:\flutter\bin\flutter.bat run`).

The app project lives in [`frontend/`](../frontend/). App id: `com.example.fit_guard_app`.

---

## A. Run in the Android emulator

**1. Boot the emulator.** This machine's AVD is named `fitguard`. Use software-GPU mode — it's
the stable one here (the hardware-GPU window crashed on this PC):
```powershell
emulator -avd fitguard -gpu swiftshader_indirect -no-snapshot-load
```
Give it 1–2 min to boot. If Android shows *"System UI isn't responding,"* click **Wait**.
List available AVDs with `emulator -list-avds`.

**2. Run the app** (in a second terminal, after it boots):
```powershell
cd frontend
flutter run
```
First build takes a few minutes; later runs are fast. While attached: **r** = hot reload,
**R** = hot restart, **q** = quit.

**Shortcut** — if the app is already installed, just open it (no rebuild):
```powershell
adb shell monkey -p com.example.fit_guard_app -c android.intent.category.LAUNCHER 1
```

---

## B. Run on a physical Android phone  *(real camera → the CV form-checker actually works)*

**On the phone (once):**
1. **Settings → About phone →** tap **Build number** 7 times (enables Developer options).
2. **Settings → System → Developer options →** turn on **USB debugging**.
3. Connect the phone to the PC with a USB cable.
4. Tap **Allow** on the *"Allow USB debugging?"* prompt (tick "always allow from this computer").

**On the PC:**
```powershell
adb devices            # your phone should appear as "device"
cd frontend
flutter run            # builds, installs, and launches on the phone
```
Grant the **camera permission** when the app asks.

**Alternative — build an APK to install or share (sideload):**
```powershell
cd frontend
flutter build apk --release
# output: build\app\outputs\flutter-apk\app-release.apk
adb install -r build\app\outputs\flutter-apk\app-release.apk
```
Or copy that `.apk` to the phone and tap it to install (allow *"install unknown apps"* for
your file manager). The release APK is debug-signed — fine for personal testing, not for the
Play Store.

---

## Checks & troubleshooting
```powershell
adb devices            # adb view (emulator + phones)
flutter devices        # Flutter's run targets
flutter doctor         # toolchain health
```
- `adb devices` shows **`unauthorized`** → re-accept the popup on the phone.
- Phone not listed → try another USB cable/port (some cables are charge-only).
- Emulator sluggish or crashing → keep `-gpu swiftshader_indirect`; avoid `-gpu auto`/`host`
  on this machine.
- Emulator data + the Gradle cache live under `D:\Android` to keep `C:` from filling up.

---
For the full setup history and emulator bring-up details, see
[docs/handoff/SESSION-STATE.md](handoff/SESSION-STATE.md).
