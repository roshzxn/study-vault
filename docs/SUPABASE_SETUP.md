# Study Vault — Supabase Account & SQL Editor Update Notes

- **Supabase Account Email:** `arunroshan1507@gmail.com`
- **Project URL:** `https://qzakyjprqtphofrutoxp.supabase.co`
- **Project Ref:** `qzakyjprqtphofrutoxp`
- **Client Config:** [supabase_config.dart](../lib/core/config/supabase_config.dart) (override with `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...` for other environments)

> **Security Note:** Never commit your database password, `service_role` key, or personal AI API keys into this file or git.

---

## 1. SQL to Run in Supabase SQL Editor (Existing Project Update)
Open **Supabase Dashboard → SQL Editor → New query**, paste and run [fix_missing_academic_sync_schema.sql](../migrations/fix_missing_academic_sync_schema.sql).

This safely and idempotently fixes:
- `PGRST205`: missing `public.academic_periods` and `public.academic_subjects` tables
- `PGRST204`: missing `academic_period_id` columns on `folders` and `materials`
- All columns sent by `SupabaseSyncService` across the 9 synced tables (`workspaces`, `academic_years`, `academic_periods`, `academic_subjects`, `folders`, `materials`, `labels`, `material_labels`, `personal_topics`), including `teacher_name`, `room`, `color_hex`, `target_attendance_percent`, `credits`, `indexing_status`, `indexing_error`, `indexed_at`, `updated_at`, and `deleted_at`
- Row Level Security (RLS) policies for `academic_periods` and `academic_subjects`
- Immediate PostgREST schema cache reload (`NOTIFY pgrst, 'reload schema';`)

---

## 2. Optional Verification Query (After Running)
```sql
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN (
    'workspaces', 'academic_years', 'academic_periods',
    'academic_subjects', 'folders', 'materials',
    'labels', 'material_labels', 'personal_topics'
  )
ORDER BY table_name;
```
Should return all **9** tables.

---

## 3. Auth Redirect URLs to Confirm
Under **Authentication → URL Configuration → Redirect URLs**, ensure these exist:
- `io.supabase.studyvault://login-callback`
- `studyvault://login-callback`

## 4. Storage Bucket Check
Confirm the `study_materials` bucket exists under **Storage**.  
*(Recommended before public Play Store launch: switch `study_materials` to private and restrict SELECT policies to authenticated owners/shared peers.)*

## 5. After Running the SQL
1. Open Study Vault on your phone.
2. Go to **Settings → Cloud Sync & Backup**.
3. Tap **Retry Sync** — the `Supabase Schema Update Required` warning banner should clear cleanly.
