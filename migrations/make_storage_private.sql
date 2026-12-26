-- =============================================================================
-- Study Vault — Optional Play Store Hardening: Private `study_materials` Bucket
-- =============================================================================
-- Run this in Supabase Dashboard -> SQL Editor when you are ready to make the
-- `study_materials` Storage bucket private instead of public.
--
-- IMPORTANT APP NOTE:
--   `SupabaseSyncService.uploadMaterialFile` currently saves `getPublicUrl(...)`
--   into `materials.remote_url`, which `FileViewScreen` uses as a fallback when
--   a PDF is not cached locally. Before running this migration in production,
--   ensure remote PDF opens request a short-lived signed URL via
--   `storage.from('study_materials').createSignedUrl(storagePath, 3600)`
--   (already used in `FileRepository` and `FileActionService`).
--
-- This script is idempotent and safe to re-run.
-- =============================================================================

-- 1. Flip bucket visibility to private
UPDATE storage.buckets
SET public = false
WHERE id = 'study_materials';

-- 2. Replace permissive read policy with owner-only read policy
--    (Extend with a `public.shares` EXISTS clause if peer cloud downloads
--    should read directly from another user's storage prefix.)
DROP POLICY IF EXISTS "Public access to study_materials" ON storage.objects;
DROP POLICY IF EXISTS "Users can read study materials" ON storage.objects;
DROP POLICY IF EXISTS "Users can read own study materials" ON storage.objects;
CREATE POLICY "Users can read own study materials" ON storage.objects
    FOR SELECT TO authenticated
    USING (
        bucket_id = 'study_materials'
        AND (storage.foldername(name))[1] = auth.uid()::text
    );

-- 3. Keep write/update/delete strictly scoped to the authenticated owner's folder
DROP POLICY IF EXISTS "Authenticated users upload study_materials" ON storage.objects;
DROP POLICY IF EXISTS "Users can upload study materials" ON storage.objects;
CREATE POLICY "Users can upload study materials" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (
        bucket_id = 'study_materials'
        AND (storage.foldername(name))[1] = auth.uid()::text
    );

DROP POLICY IF EXISTS "Authenticated users update own study_materials" ON storage.objects;
DROP POLICY IF EXISTS "Users can update own study materials" ON storage.objects;
CREATE POLICY "Users can update own study materials" ON storage.objects
    FOR UPDATE TO authenticated
    USING (
        bucket_id = 'study_materials'
        AND (storage.foldername(name))[1] = auth.uid()::text
    )
    WITH CHECK (
        bucket_id = 'study_materials'
        AND (storage.foldername(name))[1] = auth.uid()::text
    );

DROP POLICY IF EXISTS "Authenticated users delete own study_materials" ON storage.objects;
DROP POLICY IF EXISTS "Users can delete own study materials" ON storage.objects;
CREATE POLICY "Users can delete own study materials" ON storage.objects
    FOR DELETE TO authenticated
    USING (
        bucket_id = 'study_materials'
        AND (storage.foldername(name))[1] = auth.uid()::text
    );
