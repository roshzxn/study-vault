-- ============================================================================
-- STUDY VAULT — Complete Idempotent Academic & Vault Sync Schema Patch
-- Fixes PostgREST errors observed on live device:
--   PGRST205: public.academic_periods / public.academic_subjects missing
--   PGRST204: folders.academic_period_id / materials.academic_period_id missing
--
-- Also ensures every column sent by SupabaseSyncService exists across all
-- 9 synced tables: workspaces, academic_years, academic_periods,
-- academic_subjects, folders, materials, labels, material_labels,
-- personal_topics.
--
-- Safe to run multiple times in Supabase SQL Editor.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Workspaces
CREATE TABLE IF NOT EXISTS public.workspaces (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    purpose TEXT NOT NULL DEFAULT 'college',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);
ALTER TABLE IF EXISTS public.workspaces
    ADD COLUMN IF NOT EXISTS purpose TEXT DEFAULT 'college',
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;
CREATE INDEX IF NOT EXISTS idx_workspaces_user_updated
    ON public.workspaces(user_id, updated_at);

-- 2. Academic Years
CREATE TABLE IF NOT EXISTS public.academic_years (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    year_name TEXT NOT NULL,
    is_current BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);
ALTER TABLE IF EXISTS public.academic_years
    ADD COLUMN IF NOT EXISTS is_current BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;
CREATE INDEX IF NOT EXISTS idx_academic_years_user_updated
    ON public.academic_years(user_id, updated_at);

-- 3. Academic Periods (Semesters / Classes)
CREATE TABLE IF NOT EXISTS public.academic_periods (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
    academic_year_id UUID NOT NULL REFERENCES public.academic_years(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    period_type TEXT NOT NULL,
    is_current BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);
ALTER TABLE IF EXISTS public.academic_periods
    ADD COLUMN IF NOT EXISTS is_current BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;
CREATE INDEX IF NOT EXISTS idx_academic_periods_user_updated
    ON public.academic_periods(user_id, updated_at);

-- 4. Academic Subjects
CREATE TABLE IF NOT EXISTS public.academic_subjects (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    academic_structure_id UUID,
    academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    code TEXT,
    description TEXT,
    order_index INTEGER DEFAULT 0,
    is_archived BOOLEAN DEFAULT false,
    teacher_name TEXT,
    room TEXT,
    color_hex TEXT,
    target_attendance_percent INTEGER DEFAULT 75,
    credits INTEGER DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);
ALTER TABLE IF EXISTS public.academic_subjects
    ADD COLUMN IF NOT EXISTS academic_structure_id UUID,
    ADD COLUMN IF NOT EXISTS academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS code TEXT,
    ADD COLUMN IF NOT EXISTS description TEXT,
    ADD COLUMN IF NOT EXISTS order_index INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS is_archived BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS teacher_name TEXT,
    ADD COLUMN IF NOT EXISTS room TEXT,
    ADD COLUMN IF NOT EXISTS color_hex TEXT,
    ADD COLUMN IF NOT EXISTS target_attendance_percent INTEGER DEFAULT 75,
    ADD COLUMN IF NOT EXISTS credits INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;
CREATE INDEX IF NOT EXISTS idx_academic_subjects_user_updated
    ON public.academic_subjects(user_id, updated_at);

-- 5. Folders (plus legacy all_migrations.sql reconciliation)
ALTER TABLE IF EXISTS public.folders DROP CONSTRAINT IF EXISTS folders_subject_id_fkey;

ALTER TABLE IF EXISTS public.folders
    ADD COLUMN IF NOT EXISTS workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS subject_id UUID,
    ADD COLUMN IF NOT EXISTS parent_id UUID,
    ADD COLUMN IF NOT EXISTS name TEXT,
    ADD COLUMN IF NOT EXISTS order_index INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS is_archived BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'folders' AND column_name = 'folder_name'
    ) THEN
        EXECUTE 'UPDATE public.folders SET name = COALESCE(name, folder_name, ''Untitled'') WHERE name IS NULL';
        EXECUTE 'ALTER TABLE public.folders ALTER COLUMN folder_name DROP NOT NULL';
    END IF;
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'folders' AND column_name = 'parent_folder_id'
    ) THEN
        EXECUTE 'UPDATE public.folders SET parent_id = COALESCE(parent_id, parent_folder_id) WHERE parent_id IS NULL';
    END IF;
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'folders' AND column_name = 'category'
    ) THEN
        EXECUTE 'ALTER TABLE public.folders ALTER COLUMN category DROP NOT NULL';
    END IF;
END $$;

-- 6. Materials (plus legacy all_migrations.sql reconciliation)
ALTER TABLE IF EXISTS public.materials DROP CONSTRAINT IF EXISTS materials_subject_id_fkey;

ALTER TABLE IF EXISTS public.materials
    ADD COLUMN IF NOT EXISTS workspace_id UUID REFERENCES public.workspaces(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS subject_id UUID,
    ADD COLUMN IF NOT EXISTS folder_id UUID REFERENCES public.folders(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS title TEXT,
    ADD COLUMN IF NOT EXISTS description TEXT,
    ADD COLUMN IF NOT EXISTS original_file_name TEXT,
    ADD COLUMN IF NOT EXISTS type TEXT DEFAULT 'PDF',
    ADD COLUMN IF NOT EXISTS content TEXT,
    ADD COLUMN IF NOT EXISTS file_path TEXT,
    ADD COLUMN IF NOT EXISTS storage_path TEXT,
    ADD COLUMN IF NOT EXISTS mime_type TEXT,
    ADD COLUMN IF NOT EXISTS file_size BIGINT DEFAULT 0,
    ADD COLUMN IF NOT EXISTS remote_url TEXT,
    ADD COLUMN IF NOT EXISTS is_favorite BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS is_archived BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS is_inbox BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS source TEXT DEFAULT 'Manual',
    ADD COLUMN IF NOT EXISTS import_status TEXT DEFAULT 'imported',
    ADD COLUMN IF NOT EXISTS content_hash TEXT,
    ADD COLUMN IF NOT EXISTS indexing_status TEXT DEFAULT 'NOT_INDEXED',
    ADD COLUMN IF NOT EXISTS indexing_error TEXT,
    ADD COLUMN IF NOT EXISTS indexed_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS last_opened_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'materials' AND column_name = 'file_type'
    ) THEN
        EXECUTE 'UPDATE public.materials SET type = COALESCE(type, file_type, ''PDF'') WHERE type IS NULL';
        EXECUTE 'ALTER TABLE public.materials ALTER COLUMN file_type DROP NOT NULL';
    END IF;
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'materials' AND column_name = 'file_size_bytes'
    ) THEN
        EXECUTE 'UPDATE public.materials SET file_size = COALESCE(NULLIF(file_size, 0), file_size_bytes, 0) WHERE COALESCE(file_size, 0) = 0';
        EXECUTE 'ALTER TABLE public.materials ALTER COLUMN file_size_bytes DROP NOT NULL';
    END IF;
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'materials' AND column_name = 'importance_level'
    ) THEN
        EXECUTE 'ALTER TABLE public.materials ALTER COLUMN importance_level DROP NOT NULL';
    END IF;
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'materials' AND column_name = 'local_path'
    ) THEN
        EXECUTE 'UPDATE public.materials SET file_path = COALESCE(file_path, local_path) WHERE file_path IS NULL';
    END IF;
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'materials' AND column_name = 'cloud_url'
    ) THEN
        EXECUTE 'UPDATE public.materials SET remote_url = COALESCE(remote_url, cloud_url) WHERE remote_url IS NULL';
    END IF;
END $$;

-- 7. Labels, Material Labels, Personal Topics (create if missing + soft-delete safety)
CREATE TABLE IF NOT EXISTS public.labels (
    id TEXT PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    color_hex TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);

ALTER TABLE public.labels
    ADD COLUMN IF NOT EXISTS color_hex TEXT,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

CREATE TABLE IF NOT EXISTS public.material_labels (
    material_id TEXT NOT NULL,
    label_id TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ,
    PRIMARY KEY (material_id, label_id)
);

ALTER TABLE public.material_labels
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

CREATE TABLE IF NOT EXISTS public.personal_topics (
    id TEXT PRIMARY KEY,
    workspace_id TEXT NOT NULL,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    order_index INTEGER DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);

ALTER TABLE public.personal_topics
    ADD COLUMN IF NOT EXISTS description TEXT,
    ADD COLUMN IF NOT EXISTS order_index INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

-- 8. Row Level Security policies (idempotent)
ALTER TABLE public.academic_periods ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.academic_subjects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.labels ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.material_labels ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.personal_topics ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'academic_periods'
          AND policyname = 'Users manage own academic_periods'
    ) THEN
        CREATE POLICY "Users manage own academic_periods"
            ON public.academic_periods FOR ALL
            USING (auth.uid() = user_id)
            WITH CHECK (auth.uid() = user_id);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'academic_subjects'
          AND policyname = 'Users manage own academic_subjects'
    ) THEN
        CREATE POLICY "Users manage own academic_subjects"
            ON public.academic_subjects FOR ALL
            USING (auth.uid() = user_id)
            WITH CHECK (auth.uid() = user_id);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'labels'
          AND policyname = 'Users manage own labels'
    ) THEN
        CREATE POLICY "Users manage own labels"
            ON public.labels FOR ALL
            USING (auth.uid() = user_id)
            WITH CHECK (auth.uid() = user_id);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'material_labels'
          AND policyname = 'Users manage own material_labels'
    ) THEN
        CREATE POLICY "Users manage own material_labels"
            ON public.material_labels FOR ALL
            USING (
                EXISTS (
                    SELECT 1 FROM public.materials m
                    WHERE m.id::text = material_labels.material_id::text
                      AND m.user_id::text = auth.uid()::text
                )
            )
            WITH CHECK (
                EXISTS (
                    SELECT 1 FROM public.materials m
                    WHERE m.id::text = material_labels.material_id::text
                      AND m.user_id::text = auth.uid()::text
                )
            );
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'personal_topics'
          AND policyname = 'Users manage own personal_topics'
    ) THEN
        CREATE POLICY "Users manage own personal_topics"
            ON public.personal_topics FOR ALL
            USING (auth.uid() = user_id)
            WITH CHECK (auth.uid() = user_id);
    END IF;
END $$;

-- Reload PostgREST schema cache immediately
NOTIFY pgrst, 'reload schema';
