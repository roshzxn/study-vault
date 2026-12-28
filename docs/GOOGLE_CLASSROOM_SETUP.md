# Google Classroom Integration Setup Guide

Study Vault connects directly to a student's real **Google Classroom** account using `google_sign_in` 7.x (Android Credential Manager / iOS) — completely separate from your Study Vault Supabase login, so college Google Workspace accounts and guest mode both work.

> **Security Note:** Never commit `client_secret` values, service-account JSONs, or `key.properties` to git. Android Credential Manager only requires the public **Web Application Client ID** (`serverClientId`) in the app, plus your Android package name and SHA-1 registered in Google Cloud Console.

---

## 1. Enable APIs in Google Cloud Console
1. Open [Google Cloud Console](https://console.cloud.google.com/) and select your project.
2. Go to **APIs & Services → Library** and enable:
   - **Google Classroom API**
   - **Google Drive API** (only used when you tap **Save Offline** on a Drive attachment)

---

## 2. Configure OAuth Consent Screen
1. Go to **APIs & Services → OAuth consent screen**.
2. Choose **External** (so both personal Gmail and college Workspace accounts can connect — verify whether your college IT allows third-party apps).
3. Add these **Scopes**:
   - Core read-only Classroom scopes (requested on Connect):
     - `https://www.googleapis.com/auth/classroom.courses.readonly`
     - `https://www.googleapis.com/auth/classroom.topics.readonly`
     - `https://www.googleapis.com/auth/classroom.coursework.me.readonly`
     - `https://www.googleapis.com/auth/classroom.courseworkmaterials.readonly`
     - `https://www.googleapis.com/auth/classroom.announcements.readonly`
     - `https://www.googleapis.com/auth/classroom.student-submissions.me.readonly`
   - Optional restricted scope (**disabled by default in public builds** so Google verification stays free & avoids CASA assessment; enable only for private builds with `--dart-define=ENABLE_GOOGLE_DRIVE_DOWNLOAD=true`):
     - `https://www.googleapis.com/auth/drive.readonly`
4. While in **Testing** mode, add your Google Classroom email address(es) under **Test users** (up to 100 users — works immediately with no Google verification delay).
   - For public Play Store / unlimited users: switch **Audience → In production**, host `site/` (`index.html`, `privacy.html`, `terms.html`), verify your domain in Search Console, and submit **only the 6 Sensitive Classroom `.readonly` scopes** for free Google OAuth verification.

---

## 3. Create OAuth 2.0 Client IDs
Under **APIs & Services → Credentials → Create Credentials → OAuth client ID**:

### A. Android Client ID
- **Application type:** Android
- **Package name:** `com.mif.studyvault`
- **SHA-1 certificate fingerprint:**
  - Debug keystore (this dev PC): `A3:23:C3:B5:6D:F7:FE:6E:8E:85:57:E5:21:59:7B:5E:70:D1:7B:2A`
  - For release/Play builds, add your **release keystore / Play App Signing SHA-1** too (`keytool -list -v -keystore your-release.jks -alias your-alias`).

### B. Web Application Client ID (used as `serverClientId`)
- **Application type:** Web application
- **Name:** `Study Vault Android Server Client`
- Copy the generated Client ID ending in `.apps.googleusercontent.com`. *(You do **not** need its client secret in the mobile app.)*

---

## 4. Connect in Study Vault
You have two options:
- **In-app (no rebuild needed):**
  1. Open **Study Vault → Classrooms** (or **Account & Preferences → Google Classroom**).
  2. Tap **Setup Guide & Web Client ID**.
  3. Paste your **Web Application Client ID** and tap **Save Client ID**.
  4. Tap **Connect Google Classroom**, pick your college/personal Google account, and approve the read-only Classroom scopes.
- **At build time (optional):**
  ```bash
  flutter build apk --release \
    --dart-define=GOOGLE_CLASSROOM_WEB_CLIENT_ID=YOUR_WEB_CLIENT_ID.apps.googleusercontent.com
  ```

---

## 5. What Syncs Automatically
- **Courses** → `Classrooms` (keeps Study Vault's built-in local classrooms separate)
- **Subjects** → Matched by name or auto-created in your active semester (`Auto-create Vault Subjects` toggle)
- **Topics & Announcements** → `Stream` & `Classwork` tabs (with Drive/YouTube/Form/Web attachment cards)
- **Assignments & Questions** → `Classwork`, `Tasks` (with due dates & completion synced from `TURNED_IN`/`RETURNED`), and `Calendar` events
- **Course Materials & Drive Attachments** → Linked into the course's **Vault Subject** immediately; tap **Save Offline** on any Drive attachment to download it locally (Google Docs/Slides/Sheets auto-export to PDF) and index it for **Gemini AI Study Mode**!
