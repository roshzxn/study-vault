# Privacy Policy — Study Vault

**Last updated:** December 29, 2026  
**App Package:** `com.mif.studyvault`  
**Contact:** *(add your public support email before publishing)*

Study Vault ("we", "our", "the app") is an offline-first academic companion designed for students. This policy explains what data the app collects, stores, and shares.

## 1. Local-First Data Storage
- By default, all academic data—workspaces, semesters, subjects, folders, notes, imported PDFs, timetables, tasks, calendar events, flashcards, quizzes, and chat history—is stored **locally on your device** in SQLite (`study_vault_local.db`).
- **Guest Mode:** You may use Study Vault completely offline without creating an account. No personal data is transmitted to our servers in Guest Mode unless you explicitly invoke an AI provider.

## 2. Optional Cloud Account & Synchronization (Supabase)
- If you create an account or sign in (email/password or Google OAuth), your email, profile name, `@username` handle, and synced academic records/files are stored in our **Supabase** backend using Row Level Security (RLS) so only you (and peers/groups you explicitly share with) can access them.
- Peer sharing uses public `@username` handles and never exposes your email address or authentication credentials.

## 3. AI Features & Bring-Your-Own-Key (BYOK)
- If you use AI Study Mode, quizzes, flashcards, or tutoring, your question and **only relevant excerpts** from your selected study materials are sent to the AI provider you configure (**Google Gemini**, **Anthropic Claude**, or a local/self-hosted **Ollama** endpoint).
- User-entered API keys are stored **encrypted on-device** using OS keystore-backed storage (`flutter_secure_storage`) and are never logged, sold, or sent to our analytics.

## 4. Optional Google Classroom & Drive Integration
- If you connect Google Classroom (separately from your Study Vault login), Study Vault requests read-only Google Classroom scopes (`courses.readonly`, `topics.readonly`, `coursework.me.readonly`, `courseworkmaterials.readonly`, `announcements.readonly`, `student-submissions.me.readonly`) to import your courses, topics, assignments, due dates, announcements, materials, and submission status into your local vault.
- In public builds, Google Drive attachments open externally in Google Drive or your browser; Study Vault does **not** request the restricted `drive.readonly` scope. (Private/developer builds compiled explicitly with `ENABLE_GOOGLE_DRIVE_DOWNLOAD=true` request `drive.readonly` only on demand when tapping **Save Offline**.)
- Study Vault's use and transfer of information received from Google APIs adheres to the **Google API Services User Data Policy**, including the Limited Use requirements. Classroom data is never sold or used for advertising, and you can disconnect anytime in **Classrooms → Google Classroom Sync → Disconnect**.

## 5. Device Permissions
- **Camera:** Used only when you scan documents/whiteboards for OCR text extraction.
- **Microphone:** Used only for Voice Study Mode, speech input, and lecture audio recording when you tap the mic/record button.
- **Files / Photo Picker:** Study Vault uses the Android System File Picker (SAF) and Photo Picker; it does **not** request broad `READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, or `READ_MEDIA_AUDIO` gallery permissions.
- **Internet / Network State:** Used for optional cloud sync and AI provider calls.

## 6. Crash & Error Handling
- Study Vault records minimal operational error diagnostics in memory and strips API keys (`AIza...`, `sk-ant-...`, `sk-...`), JWTs, Bearer tokens, and email addresses. We do **not** sell user data or serve third-party behavioral ads.

## 7. Data Export & Account Deletion
- You can export your data or permanently delete your account and all associated local and cloud records anytime in-app via **Profile → Settings → Data Privacy & Encryption → Delete Account & All Data**.
- Logout immediately purges all user-scoped records across local SQLite tables to protect shared devices.

## 8. Children's Privacy
Study Vault is intended for students aged 13 and older (or the applicable minimum age in your jurisdiction).

## 9. Changes to This Policy
We may update this Privacy Policy as features evolve. Updates will be reflected by the "Last updated" date above.
