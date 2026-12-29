# Google OAuth Verification Submission Kit — Study Vault

Copy-paste kit for passing **Google OAuth Sensitive Scope Verification** (free, no CASA security assessment required) so **unlimited users** can connect Google Classroom.

---

## 1. Branding Fields (`Google Auth platform → Branding`)

| Field | Value to Paste |
|---|---|
| **App name** | `Study Vault` |
| **User support email** | *(your chosen public support email — must also replace `SUPPORT_EMAIL_HERE` on the live site)* |
| **App logo** | Upload `sv-logo.png` (or `site/logo.png`, 256×256) |
| **Application home page** | `https://roshzxn.github.io/study-vault/` *(or your custom domain if attached)* |
| **Application privacy policy link** | `https://roshzxn.github.io/study-vault/privacy.html` |
| **Application terms of service link** | `https://roshzxn.github.io/study-vault/terms.html` |
| **Authorized domains** | Your custom domain *(note: Google Search Console requires domain ownership — for a free `.github.io` URL you may need a custom domain attached to GitHub Pages or Vercel)* |
| **Developer contact email** | *(your public/developer email)* |

---

## 2. Exact Scope List (`Google Auth platform → Data Access`)

Keep **only** these 6 **Sensitive** scopes (remove `drive.readonly` completely before submitting!):
1. `https://www.googleapis.com/auth/classroom.courses.readonly`
2. `https://www.googleapis.com/auth/classroom.topics.readonly`
3. `https://www.googleapis.com/auth/classroom.coursework.me.readonly`
4. `https://www.googleapis.com/auth/classroom.courseworkmaterials.readonly`
5. `https://www.googleapis.com/auth/classroom.announcements.readonly`
6. `https://www.googleapis.com/auth/classroom.student-submissions.me.readonly`

---

## 3. Ready-to-Paste Scope Justification (`Verification Center`)

> Study Vault is an offline-first academic organizer for students. When a student voluntarily connects Google Classroom (separately from app login), Study Vault requests strictly read-only scopes to display their own enrolled courses, syllabus topics, assignments, due dates, class materials, announcements, and submission status inside Study Vault's Classrooms, Tasks, Calendar, and Vault Subject views. Study Vault never creates, modifies, submits, or deletes anything in Google Classroom, does not request Google Drive access (`drive.readonly`), never sells Google user data, and never serves ads.
>
> - `classroom.courses.readonly`: Displays enrolled courses and maps each course to a matching local subject.
> - `classroom.topics.readonly`: Groups synced classwork and materials by unit/topic.
> - `classroom.coursework.me.readonly`: Imports assignments, questions, and due dates into Tasks and Calendar.
> - `classroom.courseworkmaterials.readonly`: Lists course material links inside the linked subject view.
> - `classroom.announcements.readonly`: Displays read-only course stream announcements.
> - `classroom.student-submissions.me.readonly`: Shows the student's own submission status (Assigned, Turned In, Graded, Late) so task completion stays accurate.

---

## 4. 90-Second Demo Video Script (Upload as Unlisted YouTube)

Record your phone screen (no private passwords visible):
1. **(0:00–0:10)** Open **Study Vault** and go to **Classrooms**.
2. **(0:10–0:25)** Tap **Connect Google Classroom** → show the Google Account Picker & full **OAuth consent screen** clearly showing app name `Study Vault` and the 6 read-only Classroom scopes. *(English UI preferred!)*
3. **(0:25–0:40)** Tap **Allow / Continue** → return to Study Vault showing **Connected** and live sync summary.
4. **(0:40–1:00)** Open one synced course → tap **Stream**, **Classwork** (filter by Topic), and **Grades** showing synced assignments & submission state.
5. **(1:00–1:15)** Open **Tasks** or **Calendar** showing the imported due date.
6. **(1:15–1:25)** Tap an attachment → show it opens externally in Google Drive/browser (no `drive.readonly` prompt).
7. **(1:25–1:30)** Briefly open the sync sheet and show the **Disconnect Google Classroom** button.

---

## 5. Pre-Submission Checklist
- [ ] Replace `SUPPORT_EMAIL_HERE` in `site/privacy.html`, `site/terms.html`, and `PRIVACY_POLICY.md` and push to `main` (GitHub Pages auto-redeploys in ~16s).
- [ ] Confirm **only the 6** `classroom.*.readonly` scopes exist in **Data Access** (`drive.readonly` removed).
- [ ] Verify your **release keystore SHA-1** (and Play App Signing SHA-1, if using Play Store) is added to your **Android OAuth Client ID** (`com.mif.studyvault`).
- [ ] Confirm your domain is verified in **Google Search Console** (if Google asks for root-domain ownership, attach a custom domain to GitHub Pages or Vercel).
- [ ] Switch **Audience → Publish app** (`In production`).
- [ ] Submit in **Verification Center** with the unlisted YouTube demo video URL.

## 6. Clean Public Release Build Command
```bash
flutter build apk --release --split-per-abi \
  --dart-define=GOOGLE_CLASSROOM_WEB_CLIENT_ID=YOUR_WEB_CLIENT_ID.apps.googleusercontent.com
```
*(No `.env` secrets, no `ENABLE_GOOGLE_DRIVE_DOWNLOAD=true`.)*
