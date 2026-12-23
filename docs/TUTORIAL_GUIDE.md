# Study Vault — Complete Tutorial Guide

Every feature in **Study Vault** also includes an interactive in-app guide with **`Skip`**, **`Skip Tour`**, and **`Skip All`** buttons. Replay or reset any guide anytime under **Profile → Settings → Help & Tutorials**.

---

## 1. Home & Workspaces
- **Dashboard cards:** Classes Today, Active Tasks, Next Exam, Daily Focus Goal, Subjects, Timetable card, and Today’s Tasks.
- **Customize Home:** Tap the sliders icon (top-right) to reorder, show, or hide cards and pick a header style (`Simple`, `Minimal`, `Classic`).
- **Switch Workspace / Semester:** Tap the semester pill in the search bar to jump between semesters (each entry now displays its Academic Year).

## 2. How to Start the Next Semester Safely
1. Tap the semester pill on **Home** → tap **`Start Next Semester`** (or go to **Settings → Manage Subjects → Start Next**).
2. Enter the new semester name (e.g. `Semester 5`) and optional Academic Year (matching years are reused automatically so no duplicates are created).
3. Optionally enable **Copy subjects** to clone selected subjects as brand-new records.
4. Confirm:
   - Your previous semester stays **safely archived** (`is_current = 0`) — **zero notes, folders, or PDFs are deleted or moved**.
   - The new semester becomes active (`is_current = 1`).
5. **Revisit past semesters:** Open the Home switcher or **Settings → Academic Year & History**.

## 3. My Vault & File Organization
- Open **Settings → Study Vault & Files** (or `/library`).
- Switch between **List**, **Grid**, and **Compact** views via the customize icon.
- Filter by **All**, **Subjects**, **Folders**, **Recent**, **Favorites**, **Downloads**, or **Trash**.
- Materials displaying the green **`AI`** pill on the title row are indexed and ready for Study Mode Q&A with page citations.
- Tap **Select** for bulk move, label, archive, or delete.

## 4. Universal `+` Quick Create & Swipe-Down Exit
- Tap **`+`** in the bottom Liquid Glass capsule from any tab to create:
  - **Task**, **Class**, **Exam / Event**, **Markdown Note**, **Folder**
  - **Import Material** (PDF, Office slides/docs, gallery images, web links, audio)
  - **Camera Scan (OCR)**, **Practice Quiz**, or **Flashcard Deck**
- **Exit smoothly:** Swipe down from the drag handle, title header, or top of the action list (when scrolled to top), or tap outside the sheet.

## 5. AI Study Assistant & Study Mode
- Open **Settings → AI Study Assistant** (or the sparkles button inside Vault).
- **Study Mode (Strict Grounding):** Answers come strictly from your uploaded materials with verifiable page citations. If your notes don’t contain the answer, the AI abstains instead of hallucinating.
- **Auto-Router:** Automatically selects between Gemini, Claude, and local Ollama models with circuit-breaker failover.
- **Security:** API keys entered in **AI Assistant Settings** are encrypted using OS keystore storage (`flutter_secure_storage`).

## 6. Planner & Custom Day-Order Timetable
- Open the **Planner** tab (second icon in the bottom capsule).
- **Weekdays vs Day Order:** Toggle **Day Order** for rotating `Day 1 .. Day N` college cycles. Tap the settings icon beside the toggle to add/remove/rename cycle days, and tap **Next Day** to advance today’s active slot.
- **Import:** Import timetable PDFs or photos and review extracted classes before saving.
- **Other tabs:** **Roadmap**, **Exams**, **Focus** (Pomodoro timer), and **Attendance**.

## 7. Calendar & Tasks
- **Calendar:** Toggle **Month / Week / Day** views to see classes, exams, holidays, and deadlines. Tap **Today** to snap back to today.
- **Tasks:** Filter by **Today**, **Upcoming**, **Assignments**, **All**, **Done**, **Subject**, or **Priority**. Tap the play button on any task to launch a Focus Timer.

## 8. Cloud Sync, Supabase Setup & Appearance Studio
- **Offline-first sync:** Changes save immediately to local SQLite and queue for Supabase sync via the outbox.
- **If you see a "Supabase Schema Update Required" banner (`PGRST205` / `PGRST204`):**
  1. Open your Supabase Dashboard → **SQL Editor**.
  2. Paste and run **`migrations/fix_missing_academic_sync_schema.sql`** from this repository.
  3. Return to **Settings → Cloud Sync & Backup** and tap **Retry Sync**.
- **Appearance Studio** (**Settings → Appearance Studio**): Pick your Accent tint (`Indigo`, `Ocean`, `Emerald`, `Amethyst`, `Amber`, `Rose`), Ambient Wallpaper mood, Glass Quality (`Liquid` / `Frosted` / `Solid`), Text Scale, and Nav Bar label mode (`Labels` / `Icons Only`).

## 9. Skipping or Replaying Tutorials
- Every in-app tour includes:
  - **`Skip`**: closes and marks only the current tour as skipped.
  - **`Skip All`**: permanently turns off all automatic tutorial prompts across the app.
- Open **Settings → Help & Tutorials** anytime to replay any single guide, toggle **Skip All Auto-Tutorials**, or tap **Reset All**.
