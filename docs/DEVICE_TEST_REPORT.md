# Study Vault — Physical Device Test Report (Vivo 1906)

**Date:** 2026-11-30  
**Device:** vivo 1906 (Android 11 / API 30, 720×1544 @ 320 dpi, 360 dp logical width)  
**Connection:** Wireless ADB (`192.168.1.138:37765`)  
**Build:** `build/app/outputs/flutter-apk/app-release.apk` (121.7 MB)  
**Package:** `com.mif.studyvault`

---

## Automated Pre-Flight Verification

| Check | Command | Result |
|---|---|---|
| Static Analysis | `flutter analyze --no-pub` | **0 issues found** (7.2 s) |
| Test Suite | `flutter test --reporter compact` | **414 / 414 tests passed** (36 s) |
| Release Build | `flutter build apk --release` | **Succeeded** (`app-release.apk`, 121.7 MB) |

---

## Real-Device Verification Matrix

| Screen / Flow | Dark Mode | Light Mode | Overflow / Crash Check | Screenshot |
|---|---|---|---|---|
| **Login** | Verified | N/A | Zero overflow, crisp OLED contrast | `screenshots/verify/01_launch.png` |
| **Home Dashboard** | Verified | Verified | Frosted bottom nav + centered `+` button; no body collapse | `screenshots/verify/02_home_dark.png`, `screenshots/verify/11_home_light.png` |
| **My Vault** | Verified | Verified | Secondary toolbar (`Filter`, `Recently updated`, View Mode, `Select`) scrollable with **0 px overflow** | `screenshots/verify/03_vault_dark.png`, `screenshots/verify/12_vault_light.png` |
| **Add Material Sheet (`+`)** | Verified | — | Glassmorphic modal with **0 px overflow** across all action cards | `screenshots/verify/04_add_sheet_dark.png` |
| **AI Chat** | Verified | Verified | `Auto-Router` AppBar pill fits cleanly with **0 px overflow**; no eager microphone permission dialog on open | `screenshots/verify/05_ai_dark.png`, `screenshots/verify/13_ai_light.png` |
| **Study Tools** | Verified | — | Segmented toggle (`Study Tools` / `Exam Planner`) and cards render cleanly | `screenshots/verify/06_study_dark.png` |
| **Profile & Settings** | Verified | Verified | Adaptive cards & readable text in both Dark and Light modes | `screenshots/verify/08_profile_dark.png`, `screenshots/verify/09_profile_scroll_dark.png`, `screenshots/verify/10_settings_light.png` |
| **Runtime Stability** | Verified | Verified | `adb logcat -d` checked for `FATAL EXCEPTION` / `AndroidRuntime` — **0 crashes** | — |
