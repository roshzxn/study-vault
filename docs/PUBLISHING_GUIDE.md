# Study Vault — Production Publishing Guide (Google Play)

**App Version:** `1.3.1+3` (bump `pubspec.yaml` build number `+4`, `+5`, ... for every upload)  
**Package ID:** `com.mif.studyvault`  
**Target SDK:** `36` (Android 16) · **Min SDK:** `24` (Android 7.0+)

---

## Step 1 — Create Your Private Upload Keystore (One-Time)
Never commit `upload-keystore.jks` or `android/key.properties` (both are gitignored). Back up the keystore + passwords in a password manager — losing it prevents future updates unless Play App Signing recovery is used.

```bash
cd android
keytool -genkey -v -keystore upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
cp key.properties.example key.properties
# Edit android/key.properties with your real storePassword / keyPassword
```

---

## Step 2 — Run the Supabase Sync Schema Patch (One-Time)
1. Open your Supabase Dashboard → **SQL Editor**.
2. Paste and run `migrations/fix_missing_academic_sync_schema.sql`.
3. Verify `public.academic_periods` and `public.academic_subjects` exist and `NOTIFY pgrst, 'reload schema'` succeeded.

---

## Step 3 — Build the Clean Public Play Store App Bundle (`.aab`)

> **Important:** Do **NOT** pass your personal `GEMINI_API_KEY` or `GOOGLE_CLIENT_SECRET` via `--dart-define-from-file=.env` into a public release binary — `--dart-define` strings can be extracted from APKs/AABs. Pass only public client config (`SUPABASE_URL`, `SUPABASE_ANON_KEY`).

```bash
flutter analyze --no-pub
flutter test --no-pub --reporter compact

flutter build appbundle --release \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLIC_ANON_KEY
```

Output bundle: `build/app/outputs/bundle/release/app-release.aab`

*(Before uploading, confirm Gradle did **NOT** print the `signing release with DEBUG key` warning.)*

---

## Step 4 — Google Play Console Checklist
- [ ] **Privacy Policy URL:** Host `PRIVACY_POLICY.md` publicly (GitHub Pages / website / Notion public page) and add your real support email.
- [ ] **Data Safety Form:** Declare email/name (if user signs in), user-uploaded academic files (synced only with account), optional AI queries sent to user-configured provider, encrypted in transit (HTTPS), and **Account Deletion** supported in-app (`Settings → Data Privacy & Encryption`).
- [ ] **Photo & Video Permissions:** Already clean — `READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, and `READ_MEDIA_AUDIO` are explicitly removed in `AndroidManifest.xml` (uses Android System Photo Picker / SAF).
- [ ] **Internal / Closed Testing:** Upload `.aab` to Internal Testing first, verify install, Guest Mode (`/welcome`), sign-in, PDF import, OCR scan, AI Study Mode, Day-Order timetable, and Cloud Sync on a real device.
- [ ] **Store Assets:** App icon (`512×512` PNG), feature graphic (`1024×500`), and 4–8 phone screenshots (`1080×2392` from your V2439).
- [ ] **Version Bump:** Update `version: 1.3.1+4` in `pubspec.yaml` (and `profile_screen.dart` subtitle if desired) before subsequent uploads.
- [ ] **Push to GitHub:** Push your 13+ commits on `feat/ui-redesign-and-academic-planner` and merge into `main` when ready.

---

## Optional Future Improvements
- Upgrade Gradle (`8.14.0 → 9.1.0`), AGP (`8.11.1 → 9.0.1`), and Kotlin (`2.2.20 → 2.3.20`) before the next major Flutter upgrade.
- ~~Replace discontinued `flutter_markdown` with `flutter_markdown_plus`.~~ *(Completed in post-v1.3.1 cleanup.)*
- Move AI calls behind a Supabase Edge Function proxy if you want to provide built-in AI credits without users entering BYOK keys.
