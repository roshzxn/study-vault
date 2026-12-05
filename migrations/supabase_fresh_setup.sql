-- ============================================================
-- STUDY VAULT — UNIFIED IDEMPOTENT SUPABASE SETUP & UPGRADE
-- Compatible with BOTH:
--   1. A brand-new / empty Supabase PostgreSQL database
--   2. An existing Study Vault database where legacy migrations
--      (e.g., all_migrations.sql) already ran partially or fully
--
-- Safe to re-run multiple times in Supabase SQL Editor:
--   - Uses CREATE TABLE IF NOT EXISTS / CREATE INDEX IF NOT EXISTS
--   - Reconciles legacy Phase 1-5 columns before creating indexes
--   - Relaxes legacy NOT NULL / FK constraints that conflict with
--     Phase 8/9/13 sync payloads while preserving existing rows
--   - Executes DROP POLICY IF EXISTS before every CREATE POLICY
-- ============================================================

-- 0. Extensions
CREATE EXTENSION IF NOT EXISTS vector;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ============================================================
-- 1. PROFILES, AUTH TRIGGER & USER PREFERENCES
-- ============================================================
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT,
    username TEXT UNIQUE,
    avatar_url TEXT,
    institution TEXT,
    degree TEXT,
    branch TEXT,
    semester TEXT,
    is_searchable BOOLEAN DEFAULT true,
    allow_group_invites TEXT DEFAULT 'anyone',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE IF EXISTS public.profiles
    ADD COLUMN IF NOT EXISTS full_name TEXT,
    ADD COLUMN IF NOT EXISTS username TEXT,
    ADD COLUMN IF NOT EXISTS avatar_url TEXT,
    ADD COLUMN IF NOT EXISTS institution TEXT,
    ADD COLUMN IF NOT EXISTS degree TEXT,
    ADD COLUMN IF NOT EXISTS branch TEXT,
    ADD COLUMN IF NOT EXISTS semester TEXT,
    ADD COLUMN IF NOT EXISTS is_searchable BOOLEAN DEFAULT true,
    ADD COLUMN IF NOT EXISTS allow_group_invites TEXT DEFAULT 'anyone',
    ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now();

CREATE INDEX IF NOT EXISTS idx_profiles_username ON public.profiles(username);
CREATE INDEX IF NOT EXISTS idx_profiles_searchable ON public.profiles(is_searchable);

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    INSERT INTO public.profiles (id, full_name, username)
    VALUES (
        NEW.id,
        COALESCE(NEW.raw_user_meta_data->>'full_name', ''),
        LOWER(SPLIT_PART(COALESCE(NEW.email, NEW.id::text), '@', 1)) || '_' || SUBSTRING(NEW.id::text, 1, 4)
    )
    ON CONFLICT (id) DO NOTHING;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

CREATE TABLE IF NOT EXISTS public.user_preferences (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
    preferred_language TEXT DEFAULT 'en',
    explanation_level TEXT DEFAULT 'Intermediate',
    voice_enabled BOOLEAN DEFAULT true,
    auto_read BOOLEAN DEFAULT false,
    speech_rate DOUBLE PRECISION DEFAULT 1.0,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now()
);

-- ============================================================
-- 2. PHASE 8 ACADEMIC SYNC HIERARCHY
--    (Workspaces -> Years -> Periods -> Subjects, Structures)
-- ============================================================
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

CREATE INDEX IF NOT EXISTS idx_workspaces_user_updated ON public.workspaces(user_id, updated_at);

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

CREATE INDEX IF NOT EXISTS idx_academic_years_user_updated ON public.academic_years(user_id, updated_at);

CREATE TABLE IF NOT EXISTS public.academic_periods (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
    academic_year_id UUID NOT NULL REFERENCES public.academic_years(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    period_type TEXT NOT NULL DEFAULT 'semester',
    is_current BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);

ALTER TABLE IF EXISTS public.academic_periods
    ADD COLUMN IF NOT EXISTS is_current BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_academic_periods_user_updated ON public.academic_periods(user_id, updated_at);

CREATE TABLE IF NOT EXISTS public.academic_structures (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    purpose TEXT,
    institution_name TEXT,
    degree TEXT,
    branch TEXT,
    academic_year TEXT,
    semester_or_class TEXT,
    stream TEXT,
    education_level TEXT,
    daily_study_goal_minutes INTEGER DEFAULT 120,
    study_preferences_json TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE IF EXISTS public.academic_structures
    ADD COLUMN IF NOT EXISTS workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS purpose TEXT,
    ADD COLUMN IF NOT EXISTS institution_name TEXT,
    ADD COLUMN IF NOT EXISTS degree TEXT,
    ADD COLUMN IF NOT EXISTS branch TEXT,
    ADD COLUMN IF NOT EXISTS academic_year TEXT,
    ADD COLUMN IF NOT EXISTS semester_or_class TEXT,
    ADD COLUMN IF NOT EXISTS stream TEXT,
    ADD COLUMN IF NOT EXISTS education_level TEXT,
    ADD COLUMN IF NOT EXISTS daily_study_goal_minutes INTEGER DEFAULT 120,
    ADD COLUMN IF NOT EXISTS study_preferences_json TEXT;

CREATE INDEX IF NOT EXISTS idx_academic_structures_user ON public.academic_structures(user_id);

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

CREATE INDEX IF NOT EXISTS idx_academic_subjects_user_updated ON public.academic_subjects(user_id, updated_at);

-- ============================================================
-- 3. FOLDERS, MATERIALS, LABELS, PERSONAL TOPICS & NOTES
--    (Includes legacy all_migrations.sql column reconciliation)
-- ============================================================
CREATE TABLE IF NOT EXISTS public.folders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
    academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    subject_id UUID,
    parent_id UUID REFERENCES public.folders(id) ON DELETE CASCADE,
    name TEXT NOT NULL DEFAULT 'Untitled',
    order_index INTEGER DEFAULT 0,
    is_archived BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);

ALTER TABLE IF EXISTS public.folders DROP CONSTRAINT IF EXISTS folders_subject_id_fkey;

ALTER TABLE IF EXISTS public.folders
    ADD COLUMN IF NOT EXISTS workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS subject_id UUID,
    ADD COLUMN IF NOT EXISTS parent_id UUID REFERENCES public.folders(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS name TEXT,
    ADD COLUMN IF NOT EXISTS order_index INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS is_archived BOOLEAN DEFAULT false,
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

CREATE INDEX IF NOT EXISTS idx_folders_user_updated ON public.folders(user_id, updated_at);

CREATE TABLE IF NOT EXISTS public.materials (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    workspace_id UUID REFERENCES public.workspaces(id) ON DELETE SET NULL,
    academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    subject_id UUID,
    folder_id UUID REFERENCES public.folders(id) ON DELETE SET NULL,
    title TEXT NOT NULL,
    description TEXT,
    original_file_name TEXT,
    type TEXT NOT NULL DEFAULT 'PDF',
    content TEXT,
    file_path TEXT,
    storage_path TEXT,
    mime_type TEXT,
    file_size BIGINT DEFAULT 0,
    remote_url TEXT,
    is_favorite BOOLEAN DEFAULT false,
    is_archived BOOLEAN DEFAULT false,
    is_inbox BOOLEAN DEFAULT false,
    source TEXT DEFAULT 'Manual',
    import_status TEXT DEFAULT 'imported',
    content_hash TEXT,
    indexing_status TEXT DEFAULT 'NOT_INDEXED',
    indexing_error TEXT,
    indexed_at TIMESTAMPTZ,
    last_opened_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);

ALTER TABLE IF EXISTS public.materials DROP CONSTRAINT IF EXISTS materials_subject_id_fkey;

ALTER TABLE IF EXISTS public.materials
    ADD COLUMN IF NOT EXISTS workspace_id UUID REFERENCES public.workspaces(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS subject_id UUID,
    ADD COLUMN IF NOT EXISTS folder_id UUID REFERENCES public.folders(id) ON DELETE SET NULL,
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

CREATE INDEX IF NOT EXISTS idx_materials_user_updated ON public.materials(user_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_materials_user_inbox ON public.materials(user_id, is_inbox);
CREATE INDEX IF NOT EXISTS idx_materials_content_hash ON public.materials(content_hash);

CREATE TABLE IF NOT EXISTS public.labels (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    color_hex TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_labels_user_updated ON public.labels(user_id, updated_at);

CREATE TABLE IF NOT EXISTS public.material_labels (
    material_id UUID NOT NULL REFERENCES public.materials(id) ON DELETE CASCADE,
    label_id UUID NOT NULL REFERENCES public.labels(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ,
    PRIMARY KEY (material_id, label_id)
);

CREATE TABLE IF NOT EXISTS public.personal_topics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    order_index INTEGER DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_personal_topics_user_updated ON public.personal_topics(user_id, updated_at);

CREATE TABLE IF NOT EXISTS public.notes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    subject_id UUID,
    folder_id UUID REFERENCES public.folders(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    content TEXT NOT NULL DEFAULT '',
    content_format TEXT NOT NULL DEFAULT 'markdown',
    summary TEXT,
    ai_generated BOOLEAN DEFAULT false,
    tags JSONB DEFAULT '[]'::jsonb,
    is_favorite BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);

ALTER TABLE IF EXISTS public.notes DROP CONSTRAINT IF EXISTS notes_subject_id_fkey;
ALTER TABLE IF EXISTS public.notes
    ADD COLUMN IF NOT EXISTS subject_id UUID,
    ADD COLUMN IF NOT EXISTS folder_id UUID REFERENCES public.folders(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS content_format TEXT NOT NULL DEFAULT 'markdown',
    ADD COLUMN IF NOT EXISTS summary TEXT,
    ADD COLUMN IF NOT EXISTS ai_generated BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS tags JSONB DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS is_favorite BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_notes_user_updated ON public.notes(user_id, updated_at);

CREATE TABLE IF NOT EXISTS public.files (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    folder_id UUID,
    subject_id UUID,
    name TEXT,
    file_type TEXT,
    storage_path TEXT,
    file_size BIGINT DEFAULT 0,
    mime_type TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE IF EXISTS public.files
    ADD COLUMN IF NOT EXISTS folder_id UUID,
    ADD COLUMN IF NOT EXISTS subject_id UUID,
    ADD COLUMN IF NOT EXISTS file_type TEXT,
    ADD COLUMN IF NOT EXISTS storage_path TEXT,
    ADD COLUMN IF NOT EXISTS file_size BIGINT DEFAULT 0,
    ADD COLUMN IF NOT EXISTS mime_type TEXT,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now();

CREATE INDEX IF NOT EXISTS idx_files_user ON public.files(user_id);

CREATE TABLE IF NOT EXISTS public.study_images (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    folder_id UUID REFERENCES public.folders(id) ON DELETE SET NULL,
    name TEXT NOT NULL,
    storage_path TEXT NOT NULL,
    mime_type TEXT,
    extracted_text TEXT,
    ocr_confidence DOUBLE PRECISION,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_study_images_user ON public.study_images(user_id);

-- ============================================================
-- 4. AI RAG & VECTOR SEARCH (DOCUMENT CHUNKS & PROCESSING)
-- ============================================================
CREATE TABLE IF NOT EXISTS public.document_processing (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    file_id UUID NOT NULL,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    status TEXT NOT NULL CHECK (status IN ('uploaded', 'processing', 'completed', 'failed')),
    error_message TEXT,
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_doc_proc_file_user ON public.document_processing(file_id, user_id);

CREATE TABLE IF NOT EXISTS public.document_chunks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    file_id UUID NOT NULL,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    content TEXT NOT NULL,
    chunk_index INTEGER NOT NULL,
    page_number INTEGER,
    token_count INTEGER,
    metadata JSONB,
    embedding vector(1536),
    created_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_doc_chunks_file_user ON public.document_chunks(file_id, user_id);

CREATE OR REPLACE FUNCTION public.match_documents (
    query_embedding vector(1536),
    match_threshold DOUBLE PRECISION,
    match_count INTEGER
)
RETURNS TABLE (
    id UUID,
    file_id UUID,
    content TEXT,
    page_number INTEGER,
    similarity DOUBLE PRECISION,
    metadata JSONB,
    file_name TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT
        dc.id,
        dc.file_id,
        dc.content,
        dc.page_number,
        1 - (dc.embedding <=> query_embedding) AS similarity,
        dc.metadata,
        COALESCE(m.title, 'Document') AS file_name
    FROM public.document_chunks dc
    LEFT JOIN public.materials m ON dc.file_id = m.id
    WHERE dc.user_id = auth.uid()
        AND 1 - (dc.embedding <=> query_embedding) > match_threshold
    ORDER BY dc.embedding <=> query_embedding
    LIMIT match_count;
END;
$$;

-- ============================================================
-- 5. PHASE 9 PEER SHARING, STUDY GROUPS, STUDY PACKS & NOTIFICATIONS
-- ============================================================
CREATE TABLE IF NOT EXISTS public.shares (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    recipient_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    resource_type TEXT NOT NULL DEFAULT 'material',
    resource_id UUID NOT NULL,
    permission TEXT NOT NULL DEFAULT 'view',
    status TEXT NOT NULL DEFAULT 'active',
    message TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_shares_owner ON public.shares(owner_id, status);
CREATE INDEX IF NOT EXISTS idx_shares_recipient ON public.shares(recipient_id, status);
CREATE INDEX IF NOT EXISTS idx_shares_resource ON public.shares(resource_id, status);

DO $$
BEGIN
    CREATE UNIQUE INDEX IF NOT EXISTS idx_shares_unique_active
        ON public.shares(owner_id, recipient_id, resource_id)
        WHERE status = 'active';
EXCEPTION WHEN unique_violation THEN
    NULL;
END $$;

CREATE TABLE IF NOT EXISTS public.study_groups (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    subject TEXT,
    invite_code TEXT UNIQUE,
    is_public BOOLEAN DEFAULT false,
    member_limit INTEGER DEFAULT 50,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);

ALTER TABLE IF EXISTS public.study_groups
    ADD COLUMN IF NOT EXISTS subject TEXT,
    ADD COLUMN IF NOT EXISTS invite_code TEXT,
    ADD COLUMN IF NOT EXISTS is_public BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS member_limit INTEGER DEFAULT 50,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'study_groups' AND column_name = 'invite_code'
    ) THEN
        ALTER TABLE public.study_groups ALTER COLUMN invite_code DROP NOT NULL;
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_study_groups_owner ON public.study_groups(owner_id);

CREATE TABLE IF NOT EXISTS public.group_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id UUID NOT NULL REFERENCES public.study_groups(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    role TEXT NOT NULL DEFAULT 'member',
    status TEXT NOT NULL DEFAULT 'invited',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    joined_at TIMESTAMPTZ,
    UNIQUE(group_id, user_id)
);

ALTER TABLE IF EXISTS public.group_members
    ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'active',
    ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ NOT NULL DEFAULT now();

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'group_members' AND column_name = 'joined_at'
    ) THEN
        ALTER TABLE public.group_members ALTER COLUMN joined_at DROP NOT NULL;
        ALTER TABLE public.group_members ALTER COLUMN joined_at DROP DEFAULT;
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_group_members_group ON public.group_members(group_id);
CREATE INDEX IF NOT EXISTS idx_group_members_user ON public.group_members(user_id, status);

CREATE TABLE IF NOT EXISTS public.group_resources (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id UUID NOT NULL REFERENCES public.study_groups(id) ON DELETE CASCADE,
    resource_id UUID NOT NULL REFERENCES public.materials(id) ON DELETE CASCADE,
    resource_type TEXT NOT NULL DEFAULT 'material',
    shared_by UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    permission TEXT NOT NULL DEFAULT 'view',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ,
    UNIQUE(group_id, resource_id)
);

ALTER TABLE IF EXISTS public.group_resources
    ADD COLUMN IF NOT EXISTS shared_by UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS permission TEXT NOT NULL DEFAULT 'view',
    ADD COLUMN IF NOT EXISTS expires_at TIMESTAMPTZ;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'group_resources' AND column_name = 'added_by'
    ) THEN
        EXECUTE 'UPDATE public.group_resources SET shared_by = COALESCE(shared_by, added_by) WHERE shared_by IS NULL';
        EXECUTE 'ALTER TABLE public.group_resources ALTER COLUMN added_by DROP NOT NULL';
    END IF;
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'group_resources' AND column_name = 'title'
    ) THEN
        EXECUTE 'ALTER TABLE public.group_resources ALTER COLUMN title DROP NOT NULL';
    END IF;
    BEGIN
        EXECUTE 'ALTER TABLE public.group_resources ADD CONSTRAINT group_resources_group_resource_unique UNIQUE (group_id, resource_id)';
    EXCEPTION WHEN duplicate_table OR duplicate_object OR unique_violation THEN
        NULL;
    END;
END $$;

CREATE INDEX IF NOT EXISTS idx_group_resources_group ON public.group_resources(group_id);

CREATE TABLE IF NOT EXISTS public.study_packs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT,
    description TEXT,
    is_public BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE IF EXISTS public.study_packs
    ADD COLUMN IF NOT EXISTS owner_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS name TEXT,
    ADD COLUMN IF NOT EXISTS is_public BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now();

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'study_packs' AND column_name = 'creator_id'
    ) THEN
        EXECUTE 'UPDATE public.study_packs SET owner_id = COALESCE(owner_id, creator_id) WHERE owner_id IS NULL';
        EXECUTE 'ALTER TABLE public.study_packs ALTER COLUMN creator_id DROP NOT NULL';
    END IF;
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'study_packs' AND column_name = 'title'
    ) THEN
        EXECUTE 'UPDATE public.study_packs SET name = COALESCE(name, title) WHERE name IS NULL';
        EXECUTE 'ALTER TABLE public.study_packs ALTER COLUMN title DROP NOT NULL';
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_study_packs_owner ON public.study_packs(owner_id);

CREATE TABLE IF NOT EXISTS public.study_pack_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    study_pack_id UUID REFERENCES public.study_packs(id) ON DELETE CASCADE,
    material_id UUID REFERENCES public.materials(id) ON DELETE CASCADE,
    order_index INTEGER DEFAULT 0,
    UNIQUE(study_pack_id, material_id)
);

ALTER TABLE IF EXISTS public.study_pack_items
    ADD COLUMN IF NOT EXISTS study_pack_id UUID REFERENCES public.study_packs(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS material_id UUID REFERENCES public.materials(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS order_index INTEGER DEFAULT 0;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'study_pack_items' AND column_name = 'pack_id'
    ) THEN
        EXECUTE 'UPDATE public.study_pack_items SET study_pack_id = COALESCE(study_pack_id, pack_id) WHERE study_pack_id IS NULL';
        EXECUTE 'ALTER TABLE public.study_pack_items ALTER COLUMN pack_id DROP NOT NULL';
    END IF;
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'study_pack_items' AND column_name = 'resource_type'
    ) THEN
        EXECUTE 'ALTER TABLE public.study_pack_items ALTER COLUMN resource_type DROP NOT NULL';
    END IF;
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'study_pack_items' AND column_name = 'resource_id'
    ) THEN
        EXECUTE 'UPDATE public.study_pack_items spi SET material_id = spi.resource_id WHERE spi.material_id IS NULL AND EXISTS (SELECT 1 FROM public.materials m WHERE m.id = spi.resource_id)';
        EXECUTE 'ALTER TABLE public.study_pack_items ALTER COLUMN resource_id DROP NOT NULL';
    END IF;
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'study_pack_items' AND column_name = 'title'
    ) THEN
        EXECUTE 'ALTER TABLE public.study_pack_items ALTER COLUMN title DROP NOT NULL';
    END IF;
    BEGIN
        EXECUTE 'CREATE UNIQUE INDEX IF NOT EXISTS idx_study_pack_items_unique ON public.study_pack_items(study_pack_id, material_id)';
    EXCEPTION WHEN unique_violation OR duplicate_table OR duplicate_object THEN
        NULL;
    END;
END $$;

CREATE INDEX IF NOT EXISTS idx_study_pack_items_pack ON public.study_pack_items(study_pack_id);

CREATE TABLE IF NOT EXISTS public.share_notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    type TEXT NOT NULL,
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    reference_id TEXT,
    reference_type TEXT,
    payload JSONB DEFAULT '{}'::jsonb,
    is_read BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE IF EXISTS public.share_notifications
    ADD COLUMN IF NOT EXISTS reference_id TEXT,
    ADD COLUMN IF NOT EXISTS reference_type TEXT,
    ADD COLUMN IF NOT EXISTS payload JSONB DEFAULT '{}'::jsonb;

CREATE INDEX IF NOT EXISTS idx_share_notifications_user_read
    ON public.share_notifications(user_id, is_read, created_at DESC);

-- Non-recursive SECURITY DEFINER helpers for Study Group policies
CREATE OR REPLACE FUNCTION public.is_study_group_owner(p_group_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM public.study_groups sg
        WHERE sg.id = p_group_id AND sg.owner_id = auth.uid()
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.is_study_group_member_or_owner(p_group_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM public.study_groups sg
        WHERE sg.id = p_group_id AND sg.owner_id = auth.uid()
    ) OR EXISTS (
        SELECT 1 FROM public.group_members gm
        WHERE gm.group_id = p_group_id
          AND gm.user_id = auth.uid()
          AND COALESCE(gm.status, 'active') IN ('active', 'invited')
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.is_active_study_group_member_or_owner(p_group_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM public.study_groups sg
        WHERE sg.id = p_group_id AND sg.owner_id = auth.uid()
    ) OR EXISTS (
        SELECT 1 FROM public.group_members gm
        WHERE gm.group_id = p_group_id
          AND gm.user_id = auth.uid()
          AND COALESCE(gm.status, 'active') = 'active'
    );
END;
$$;

-- Compatibility alias for legacy helper name
CREATE OR REPLACE FUNCTION public.is_member_or_owner(p_group_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN public.is_study_group_member_or_owner(p_group_id);
END;
$$;

-- ============================================================
-- 6. PHASE 10 DIGITAL CLASSROOM SUITE
-- ============================================================
CREATE TABLE IF NOT EXISTS public.classrooms (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    section TEXT,
    subject TEXT,
    room TEXT,
    code TEXT NOT NULL UNIQUE,
    description TEXT,
    banner_theme TEXT DEFAULT 'indigo',
    creator_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    creator_name TEXT NOT NULL,
    creator_avatar TEXT,
    academic_subject_id UUID,
    student_count INTEGER DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_classrooms_code ON public.classrooms(code);
CREATE INDEX IF NOT EXISTS idx_classrooms_creator ON public.classrooms(creator_id);

CREATE TABLE IF NOT EXISTS public.classroom_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    classroom_id UUID NOT NULL REFERENCES public.classrooms(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    role TEXT NOT NULL DEFAULT 'student' CHECK (role IN ('teacher', 'student', 'ta')),
    name TEXT NOT NULL,
    email TEXT,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    CONSTRAINT uq_classroom_member UNIQUE (classroom_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_members_classroom_user ON public.classroom_members(classroom_id, user_id);
CREATE INDEX IF NOT EXISTS idx_members_user ON public.classroom_members(user_id);

CREATE TABLE IF NOT EXISTS public.classroom_topics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    classroom_id UUID NOT NULL REFERENCES public.classrooms(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    order_index INTEGER DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_classroom_topics_class ON public.classroom_topics(classroom_id);

CREATE TABLE IF NOT EXISTS public.classroom_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    classroom_id UUID NOT NULL REFERENCES public.classrooms(id) ON DELETE CASCADE,
    topic_id UUID REFERENCES public.classroom_topics(id) ON DELETE SET NULL,
    type TEXT NOT NULL DEFAULT 'assignment' CHECK (type IN ('assignment', 'material', 'quiz', 'question')),
    title TEXT NOT NULL,
    description TEXT,
    due_date TIMESTAMPTZ,
    max_points INTEGER DEFAULT 100,
    rubric_json JSONB,
    attachment_ids JSONB,
    creator_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_classroom_items_class ON public.classroom_items(classroom_id);
CREATE INDEX IF NOT EXISTS idx_classroom_items_topic ON public.classroom_items(topic_id);

CREATE TABLE IF NOT EXISTS public.classroom_submissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    classroom_id UUID NOT NULL REFERENCES public.classrooms(id) ON DELETE CASCADE,
    item_id UUID NOT NULL REFERENCES public.classroom_items(id) ON DELETE CASCADE,
    student_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    student_name TEXT NOT NULL,
    student_email TEXT,
    status TEXT NOT NULL DEFAULT 'assigned' CHECK (status IN ('assigned', 'submitted', 'graded', 'returned', 'late')),
    submitted_at TIMESTAMPTZ,
    content TEXT,
    attached_material_ids JSONB,
    grade DOUBLE PRECISION,
    teacher_feedback TEXT,
    ai_suggested_score DOUBLE PRECISION,
    ai_feedback_draft TEXT,
    rubric_scores_json JSONB,
    graded_at TIMESTAMPTZ,
    CONSTRAINT uq_classroom_submission UNIQUE (classroom_id, item_id, student_id)
);

CREATE INDEX IF NOT EXISTS idx_submissions_item ON public.classroom_submissions(item_id);
CREATE INDEX IF NOT EXISTS idx_submissions_student ON public.classroom_submissions(student_id);

CREATE TABLE IF NOT EXISTS public.classroom_announcements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    classroom_id UUID NOT NULL REFERENCES public.classrooms(id) ON DELETE CASCADE,
    author_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    author_name TEXT NOT NULL,
    author_role TEXT DEFAULT 'teacher',
    content TEXT NOT NULL,
    is_pinned BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_announcements_class ON public.classroom_announcements(classroom_id);

CREATE OR REPLACE FUNCTION public.is_classroom_member(cid UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM public.classroom_members
        WHERE classroom_id = cid AND user_id = auth.uid()
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.is_classroom_teacher(cid UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM public.classroom_members
        WHERE classroom_id = cid AND user_id = auth.uid() AND role = 'teacher'
    );
END;
$$;

-- ============================================================
-- 7. AUXILIARY APP TABLES (FLASHCARDS, PROGRESS, EXAMS, FEEDBACK)
-- ============================================================
CREATE TABLE IF NOT EXISTS public.flashcards (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    folder_id UUID,
    topic TEXT,
    front TEXT,
    back TEXT,
    mastery_level INTEGER DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    last_reviewed TIMESTAMPTZ,
    next_review_date TIMESTAMPTZ,
    interval_days INTEGER DEFAULT 0,
    repetitions INTEGER DEFAULT 0,
    ease_factor DOUBLE PRECISION DEFAULT 2.5
);

ALTER TABLE IF EXISTS public.flashcards
    ADD COLUMN IF NOT EXISTS next_review_date TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS interval_days INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS repetitions INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS ease_factor DOUBLE PRECISION DEFAULT 2.5;

CREATE INDEX IF NOT EXISTS idx_flashcards_user_topic ON public.flashcards(user_id, topic);

CREATE TABLE IF NOT EXISTS public.topic_progress (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    topic TEXT NOT NULL,
    attempts INTEGER DEFAULT 0,
    correct INTEGER DEFAULT 0,
    incorrect INTEGER DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(user_id, topic)
);

CREATE TABLE IF NOT EXISTS public.exams (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    exam_date TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_exams_user_date ON public.exams(user_id, exam_date);

CREATE TABLE IF NOT EXISTS public.feedback (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    category TEXT,
    title TEXT,
    description TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.ai_feedback (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL DEFAULT auth.uid(),
    message_id TEXT NOT NULL,
    is_helpful BOOLEAN,
    feedback_text TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ============================================================
-- 8. PHASE 13 STUDENT ACADEMIC PLANNER TABLES
-- ============================================================
CREATE TABLE IF NOT EXISTS public.exam_goals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
    academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    subject_id UUID REFERENCES public.academic_subjects(id) ON DELETE SET NULL,
    title TEXT NOT NULL,
    subject TEXT NOT NULL,
    target_date TIMESTAMPTZ NOT NULL,
    exam_time TEXT,
    room TEXT,
    difficulty TEXT,
    daily_study_time TEXT,
    topics_json TEXT,
    syllabus_percent INTEGER DEFAULT 0,
    is_completed BOOLEAN DEFAULT false,
    completed_at TIMESTAMPTZ,
    reminder_days_before INTEGER DEFAULT 3,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE IF EXISTS public.exam_goals
    ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS subject_id UUID REFERENCES public.academic_subjects(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS exam_time TEXT,
    ADD COLUMN IF NOT EXISTS room TEXT,
    ADD COLUMN IF NOT EXISTS difficulty TEXT,
    ADD COLUMN IF NOT EXISTS daily_study_time TEXT,
    ADD COLUMN IF NOT EXISTS topics_json TEXT,
    ADD COLUMN IF NOT EXISTS syllabus_percent INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS is_completed BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS completed_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS reminder_days_before INTEGER DEFAULT 3,
    ADD COLUMN IF NOT EXISTS notes TEXT;

CREATE INDEX IF NOT EXISTS idx_exam_goals_user_date ON public.exam_goals(user_id, target_date);

CREATE TABLE IF NOT EXISTS public.academic_tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
    academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    subject_id UUID REFERENCES public.academic_subjects(id) ON DELETE SET NULL,
    classroom_item_id TEXT,
    title TEXT NOT NULL,
    description TEXT,
    task_type TEXT NOT NULL DEFAULT 'task',
    priority INTEGER DEFAULT 1,
    due_date TIMESTAMPTZ,
    reminder_at TIMESTAMPTZ,
    is_completed BOOLEAN DEFAULT false,
    completed_at TIMESTAMPTZ,
    checklist_json TEXT,
    estimated_minutes INTEGER DEFAULT 30,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ,
    remote_updated_at TIMESTAMPTZ,
    sync_status TEXT DEFAULT 'synced'
);
CREATE INDEX IF NOT EXISTS idx_academic_tasks_user_due ON public.academic_tasks(user_id, due_date);
CREATE INDEX IF NOT EXISTS idx_academic_tasks_user_subj ON public.academic_tasks(user_id, subject_id);

CREATE TABLE IF NOT EXISTS public.timetable_entries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
    academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    subject_id UUID REFERENCES public.academic_subjects(id) ON DELETE SET NULL,
    title TEXT NOT NULL,
    entry_type TEXT NOT NULL DEFAULT 'class',
    day_of_week INTEGER NOT NULL,
    start_minutes INTEGER NOT NULL,
    end_minutes INTEGER NOT NULL,
    teacher_name TEXT,
    room TEXT,
    is_recurring BOOLEAN DEFAULT true,
    specific_date TEXT,
    color_hex TEXT,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_timetable_entries_user_day ON public.timetable_entries(user_id, day_of_week);

CREATE TABLE IF NOT EXISTS public.academic_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
    academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    subject_id UUID REFERENCES public.academic_subjects(id) ON DELETE SET NULL,
    title TEXT NOT NULL,
    event_type TEXT NOT NULL DEFAULT 'event',
    start_date TIMESTAMPTZ NOT NULL,
    end_date TIMESTAMPTZ,
    is_all_day BOOLEAN DEFAULT true,
    reminder_at TIMESTAMPTZ,
    color_hex TEXT,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_academic_events_user_date ON public.academic_events(user_id, start_date);

CREATE TABLE IF NOT EXISTS public.study_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
    academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    subject_id UUID REFERENCES public.academic_subjects(id) ON DELETE SET NULL,
    task_id UUID REFERENCES public.academic_tasks(id) ON DELETE SET NULL,
    title TEXT NOT NULL,
    session_type TEXT NOT NULL DEFAULT 'pomodoro',
    planned_minutes INTEGER DEFAULT 25,
    actual_minutes INTEGER DEFAULT 0,
    started_at TIMESTAMPTZ NOT NULL,
    ended_at TIMESTAMPTZ,
    is_completed BOOLEAN DEFAULT false,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_study_sessions_user_start ON public.study_sessions(user_id, started_at);

CREATE TABLE IF NOT EXISTS public.attendance_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
    academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL,
    subject_id UUID NOT NULL REFERENCES public.academic_subjects(id) ON DELETE CASCADE,
    timetable_entry_id UUID REFERENCES public.timetable_entries(id) ON DELETE SET NULL,
    session_date DATE NOT NULL,
    status TEXT NOT NULL DEFAULT 'present',
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_attendance_records_user_subj ON public.attendance_records(user_id, subject_id);

CREATE TABLE IF NOT EXISTS public.in_app_reminders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    entity_type TEXT NOT NULL,
    entity_id TEXT NOT NULL,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    trigger_at TIMESTAMPTZ NOT NULL,
    is_read BOOLEAN DEFAULT false,
    is_dismissed BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_in_app_reminders_user_read ON public.in_app_reminders(user_id, is_read, is_dismissed);

-- ============================================================
-- 9. ROW LEVEL SECURITY (RLS) POLICIES (100% IDEMPOTENT)
-- ============================================================

-- Profiles
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view searchable profiles" ON public.profiles;
CREATE POLICY "Users can view searchable profiles" ON public.profiles
    FOR SELECT TO authenticated
    USING (is_searchable = true OR id = auth.uid());

DROP POLICY IF EXISTS "Users can insert own profile" ON public.profiles;
CREATE POLICY "Users can insert own profile" ON public.profiles
    FOR INSERT TO authenticated
    WITH CHECK (id = auth.uid());

DROP POLICY IF EXISTS "Users can update own profile" ON public.profiles;
CREATE POLICY "Users can update own profile" ON public.profiles
    FOR UPDATE TO authenticated
    USING (id = auth.uid())
    WITH CHECK (id = auth.uid());

-- User Preferences
ALTER TABLE public.user_preferences ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage their own preferences" ON public.user_preferences;
CREATE POLICY "Users can manage their own preferences" ON public.user_preferences
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- Phase 8 Sync Tables
ALTER TABLE public.workspaces ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users own workspaces" ON public.workspaces;
DROP POLICY IF EXISTS "Users can manage own workspaces" ON public.workspaces;
CREATE POLICY "Users can manage own workspaces" ON public.workspaces
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.academic_years ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users own academic years" ON public.academic_years;
DROP POLICY IF EXISTS "Users can manage own academic years" ON public.academic_years;
CREATE POLICY "Users can manage own academic years" ON public.academic_years
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.academic_periods ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage own academic periods" ON public.academic_periods;
CREATE POLICY "Users can manage own academic periods" ON public.academic_periods
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.academic_structures ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage own academic structures" ON public.academic_structures;
CREATE POLICY "Users can manage own academic structures" ON public.academic_structures
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.academic_subjects ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage own subjects" ON public.academic_subjects;
CREATE POLICY "Users can manage own subjects" ON public.academic_subjects
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.folders ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users own folders" ON public.folders;
DROP POLICY IF EXISTS "Users can manage own folders" ON public.folders;
CREATE POLICY "Users can manage own folders" ON public.folders
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.materials ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users own materials" ON public.materials;
DROP POLICY IF EXISTS "Users can manage own materials" ON public.materials;
DROP POLICY IF EXISTS "Users can select own or permitted shared materials" ON public.materials;
DROP POLICY IF EXISTS "Owners can modify own materials" ON public.materials;
DROP POLICY IF EXISTS "Owners can insert own materials" ON public.materials;
DROP POLICY IF EXISTS "Owners can update own materials" ON public.materials;
DROP POLICY IF EXISTS "Owners can delete own materials" ON public.materials;

CREATE POLICY "Users can select own or permitted shared materials" ON public.materials
    FOR SELECT TO authenticated
    USING (
        auth.uid() = user_id OR
        EXISTS (
            SELECT 1 FROM public.shares s
            WHERE s.resource_id = public.materials.id
              AND s.recipient_id = auth.uid()
              AND s.status = 'active'
              AND (s.expires_at IS NULL OR s.expires_at > now())
              AND s.revoked_at IS NULL
        ) OR
        EXISTS (
            SELECT 1 FROM public.group_resources gr
            JOIN public.group_members gm ON gm.group_id = gr.group_id
            WHERE gr.resource_id = public.materials.id
              AND gm.user_id = auth.uid()
              AND COALESCE(gm.status, 'active') = 'active'
              AND (gr.expires_at IS NULL OR gr.expires_at > now())
        )
    );

CREATE POLICY "Owners can insert own materials" ON public.materials
    FOR INSERT TO authenticated
    WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Owners can update own materials" ON public.materials
    FOR UPDATE TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Owners can delete own materials" ON public.materials
    FOR DELETE TO authenticated
    USING (auth.uid() = user_id);

ALTER TABLE public.labels ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage own labels" ON public.labels;
CREATE POLICY "Users can manage own labels" ON public.labels
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.material_labels ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage own material labels" ON public.material_labels;
CREATE POLICY "Users can manage own material labels" ON public.material_labels
    FOR ALL USING (
        EXISTS (
            SELECT 1 FROM public.materials m
            WHERE m.id = material_labels.material_id AND m.user_id = auth.uid()
        )
    );

ALTER TABLE public.personal_topics ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage own personal topics" ON public.personal_topics;
CREATE POLICY "Users can manage own personal topics" ON public.personal_topics
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.notes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users own notes" ON public.notes;
DROP POLICY IF EXISTS "Users can manage own notes" ON public.notes;
CREATE POLICY "Users can manage own notes" ON public.notes
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.files ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage own files" ON public.files;
CREATE POLICY "Users can manage own files" ON public.files
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.study_images ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users own study images" ON public.study_images;
DROP POLICY IF EXISTS "Users can manage their own study images" ON public.study_images;
CREATE POLICY "Users can manage their own study images" ON public.study_images
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.document_processing ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users own document processing" ON public.document_processing;
CREATE POLICY "Users own document processing" ON public.document_processing
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.document_chunks ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users own document chunks" ON public.document_chunks;
CREATE POLICY "Users own document chunks" ON public.document_chunks
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- Phase 9 Sharing & Collaboration
ALTER TABLE public.shares ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view shares they sent or received" ON public.shares;
DROP POLICY IF EXISTS "Users can create shares" ON public.shares;
DROP POLICY IF EXISTS "Users can update their shares" ON public.shares;
DROP POLICY IF EXISTS "Users can view shares involving them" ON public.shares;
DROP POLICY IF EXISTS "Users can create shares as owner" ON public.shares;
DROP POLICY IF EXISTS "Owners can update their shares" ON public.shares;
DROP POLICY IF EXISTS "Owners can delete their shares" ON public.shares;

CREATE POLICY "Users can view shares involving them" ON public.shares
    FOR SELECT TO authenticated
    USING (auth.uid() = owner_id OR auth.uid() = recipient_id);

CREATE POLICY "Users can create shares as owner" ON public.shares
    FOR INSERT TO authenticated
    WITH CHECK (auth.uid() = owner_id);

CREATE POLICY "Owners can update their shares" ON public.shares
    FOR UPDATE TO authenticated
    USING (auth.uid() = owner_id OR auth.uid() = recipient_id)
    WITH CHECK (auth.uid() = owner_id OR auth.uid() = recipient_id);

CREATE POLICY "Owners can delete their shares" ON public.shares
    FOR DELETE TO authenticated
    USING (auth.uid() = owner_id);

ALTER TABLE public.study_groups ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Members can view study groups" ON public.study_groups;
DROP POLICY IF EXISTS "Users can create groups" ON public.study_groups;
DROP POLICY IF EXISTS "Owners can update groups" ON public.study_groups;
DROP POLICY IF EXISTS "Members can view their groups" ON public.study_groups;
DROP POLICY IF EXISTS "Owners can create study groups" ON public.study_groups;
DROP POLICY IF EXISTS "Owners can update study groups" ON public.study_groups;
DROP POLICY IF EXISTS "Owners can delete study groups" ON public.study_groups;

CREATE POLICY "Members can view their groups" ON public.study_groups
    FOR SELECT TO authenticated
    USING (public.is_study_group_member_or_owner(id));

CREATE POLICY "Owners can create study groups" ON public.study_groups
    FOR INSERT TO authenticated
    WITH CHECK (auth.uid() = owner_id);

CREATE POLICY "Owners can update study groups" ON public.study_groups
    FOR UPDATE TO authenticated
    USING (auth.uid() = owner_id)
    WITH CHECK (auth.uid() = owner_id);

CREATE POLICY "Owners can delete study groups" ON public.study_groups
    FOR DELETE TO authenticated
    USING (auth.uid() = owner_id);

ALTER TABLE public.group_members ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Group members can view other members" ON public.group_members;
DROP POLICY IF EXISTS "Join group as member" ON public.group_members;
DROP POLICY IF EXISTS "Members and owners can view group members" ON public.group_members;
DROP POLICY IF EXISTS "Owners can add or invite group members" ON public.group_members;
DROP POLICY IF EXISTS "Members can update their own status or owner can update roles" ON public.group_members;
DROP POLICY IF EXISTS "Members can leave or owner can remove" ON public.group_members;

CREATE POLICY "Members and owners can view group members" ON public.group_members
    FOR SELECT TO authenticated
    USING (auth.uid() = user_id OR public.is_study_group_member_or_owner(group_id));

CREATE POLICY "Owners can add or invite group members" ON public.group_members
    FOR INSERT TO authenticated
    WITH CHECK (public.is_study_group_owner(group_id) OR auth.uid() = user_id);

CREATE POLICY "Members can update their own status or owner can update roles" ON public.group_members
    FOR UPDATE TO authenticated
    USING (auth.uid() = user_id OR public.is_study_group_owner(group_id));

CREATE POLICY "Members can leave or owner can remove" ON public.group_members
    FOR DELETE TO authenticated
    USING (auth.uid() = user_id OR public.is_study_group_owner(group_id));

ALTER TABLE public.group_resources ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Members view group resources" ON public.group_resources;
DROP POLICY IF EXISTS "Members add group resources" ON public.group_resources;
DROP POLICY IF EXISTS "Active group members can view group resources" ON public.group_resources;
DROP POLICY IF EXISTS "Active group members can share resources to group" ON public.group_resources;
DROP POLICY IF EXISTS "Sharer or group owner can remove shared resource" ON public.group_resources;

CREATE POLICY "Active group members can view group resources" ON public.group_resources
    FOR SELECT TO authenticated
    USING (public.is_active_study_group_member_or_owner(group_id));

CREATE POLICY "Active group members can share resources to group" ON public.group_resources
    FOR INSERT TO authenticated
    WITH CHECK (auth.uid() = shared_by AND public.is_active_study_group_member_or_owner(group_id));

CREATE POLICY "Sharer or group owner can remove shared resource" ON public.group_resources
    FOR DELETE TO authenticated
    USING (auth.uid() = shared_by OR public.is_study_group_owner(group_id));

ALTER TABLE public.study_packs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "View study packs" ON public.study_packs;
DROP POLICY IF EXISTS "Create study pack" ON public.study_packs;
DROP POLICY IF EXISTS "Update study pack" ON public.study_packs;
DROP POLICY IF EXISTS "Users can view accessible study packs" ON public.study_packs;
DROP POLICY IF EXISTS "Users can manage own study packs" ON public.study_packs;
DROP POLICY IF EXISTS "Owners can insert study packs" ON public.study_packs;
DROP POLICY IF EXISTS "Owners can update study packs" ON public.study_packs;
DROP POLICY IF EXISTS "Owners can delete study packs" ON public.study_packs;

CREATE POLICY "Users can view accessible study packs" ON public.study_packs
    FOR SELECT TO authenticated
    USING (
        auth.uid() = owner_id OR
        COALESCE(is_public, false) = true OR
        EXISTS (
            SELECT 1 FROM public.shares s
            WHERE s.resource_id = public.study_packs.id
              AND s.recipient_id = auth.uid()
              AND s.status = 'active'
              AND (s.expires_at IS NULL OR s.expires_at > now())
              AND s.revoked_at IS NULL
        )
    );

CREATE POLICY "Owners can insert study packs" ON public.study_packs
    FOR INSERT TO authenticated
    WITH CHECK (auth.uid() = owner_id);

CREATE POLICY "Owners can update study packs" ON public.study_packs
    FOR UPDATE TO authenticated
    USING (auth.uid() = owner_id)
    WITH CHECK (auth.uid() = owner_id);

CREATE POLICY "Owners can delete study packs" ON public.study_packs
    FOR DELETE TO authenticated
    USING (auth.uid() = owner_id);

ALTER TABLE public.study_pack_items ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "View pack items" ON public.study_pack_items;
DROP POLICY IF EXISTS "Add pack items" ON public.study_pack_items;
DROP POLICY IF EXISTS "Users can view items of accessible study packs" ON public.study_pack_items;
DROP POLICY IF EXISTS "Pack owners can manage pack items" ON public.study_pack_items;
DROP POLICY IF EXISTS "Pack owners can insert pack items" ON public.study_pack_items;
DROP POLICY IF EXISTS "Pack owners can update pack items" ON public.study_pack_items;
DROP POLICY IF EXISTS "Pack owners can delete pack items" ON public.study_pack_items;

CREATE POLICY "Users can view items of accessible study packs" ON public.study_pack_items
    FOR SELECT TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.study_packs sp
            WHERE sp.id = study_pack_items.study_pack_id
              AND (
                  sp.owner_id = auth.uid() OR
                  COALESCE(sp.is_public, false) = true OR
                  EXISTS (
                      SELECT 1 FROM public.shares s
                      WHERE s.resource_id = sp.id
                        AND s.recipient_id = auth.uid()
                        AND s.status = 'active'
                        AND (s.expires_at IS NULL OR s.expires_at > now())
                        AND s.revoked_at IS NULL
                  )
              )
        )
    );

CREATE POLICY "Pack owners can manage pack items" ON public.study_pack_items
    FOR ALL TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.study_packs sp
            WHERE sp.id = study_pack_items.study_pack_id AND sp.owner_id = auth.uid()
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.study_packs sp
            WHERE sp.id = study_pack_items.study_pack_id AND sp.owner_id = auth.uid()
        )
    );

ALTER TABLE public.share_notifications ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users own notifications" ON public.share_notifications;
DROP POLICY IF EXISTS "Users can view their notifications" ON public.share_notifications;
DROP POLICY IF EXISTS "Authenticated users can create notifications for others" ON public.share_notifications;
DROP POLICY IF EXISTS "Users can update their notifications (e.g. mark read)" ON public.share_notifications;
DROP POLICY IF EXISTS "Users can delete their notifications" ON public.share_notifications;

CREATE POLICY "Users can view their notifications" ON public.share_notifications
    FOR SELECT TO authenticated
    USING (auth.uid() = user_id);

CREATE POLICY "Authenticated users can create notifications for others" ON public.share_notifications
    FOR INSERT TO authenticated
    WITH CHECK (auth.role() = 'authenticated');

CREATE POLICY "Users can update their notifications (e.g. mark read)" ON public.share_notifications
    FOR UPDATE TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete their notifications" ON public.share_notifications
    FOR DELETE TO authenticated
    USING (auth.uid() = user_id);

-- Phase 10 Classrooms
ALTER TABLE public.classrooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_topics ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_announcements ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view classrooms they are a member of" ON public.classrooms;
CREATE POLICY "Users can view classrooms they are a member of"
    ON public.classrooms FOR SELECT
    USING (public.is_classroom_member(id) OR creator_id = auth.uid());

DROP POLICY IF EXISTS "Users can create classrooms" ON public.classrooms;
CREATE POLICY "Users can create classrooms"
    ON public.classrooms FOR INSERT
    WITH CHECK (auth.uid() = creator_id);

DROP POLICY IF EXISTS "Teachers can update their classrooms" ON public.classrooms;
CREATE POLICY "Teachers can update their classrooms"
    ON public.classrooms FOR UPDATE
    USING (creator_id = auth.uid() OR public.is_classroom_teacher(id));

DROP POLICY IF EXISTS "Teachers can delete their classrooms" ON public.classrooms;
CREATE POLICY "Teachers can delete their classrooms"
    ON public.classrooms FOR DELETE
    USING (creator_id = auth.uid());

DROP POLICY IF EXISTS "Members can view other members in their classroom" ON public.classroom_members;
CREATE POLICY "Members can view other members in their classroom"
    ON public.classroom_members FOR SELECT
    USING (public.is_classroom_member(classroom_id));

DROP POLICY IF EXISTS "Authenticated users can join classrooms" ON public.classroom_members;
CREATE POLICY "Authenticated users can join classrooms"
    ON public.classroom_members FOR INSERT
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Members can view classroom topics" ON public.classroom_topics;
CREATE POLICY "Members can view classroom topics"
    ON public.classroom_topics FOR SELECT
    USING (public.is_classroom_member(classroom_id));

DROP POLICY IF EXISTS "Teachers can create and manage topics" ON public.classroom_topics;
CREATE POLICY "Teachers can create and manage topics"
    ON public.classroom_topics FOR ALL
    USING (public.is_classroom_teacher(classroom_id));

DROP POLICY IF EXISTS "Members can view classroom items" ON public.classroom_items;
CREATE POLICY "Members can view classroom items"
    ON public.classroom_items FOR SELECT
    USING (public.is_classroom_member(classroom_id));

DROP POLICY IF EXISTS "Teachers can create and edit items" ON public.classroom_items;
CREATE POLICY "Teachers can create and edit items"
    ON public.classroom_items FOR ALL
    USING (public.is_classroom_teacher(classroom_id));

DROP POLICY IF EXISTS "Students can view and edit their own submissions" ON public.classroom_submissions;
CREATE POLICY "Students can view and edit their own submissions"
    ON public.classroom_submissions FOR SELECT
    USING (student_id = auth.uid() OR public.is_classroom_teacher(classroom_id));

DROP POLICY IF EXISTS "Students can create and update their submissions" ON public.classroom_submissions;
CREATE POLICY "Students can create and update their submissions"
    ON public.classroom_submissions FOR INSERT
    WITH CHECK (student_id = auth.uid());

DROP POLICY IF EXISTS "Students or teachers can update submissions" ON public.classroom_submissions;
CREATE POLICY "Students or teachers can update submissions"
    ON public.classroom_submissions FOR UPDATE
    USING (student_id = auth.uid() OR public.is_classroom_teacher(classroom_id));

DROP POLICY IF EXISTS "Members can view classroom announcements" ON public.classroom_announcements;
CREATE POLICY "Members can view classroom announcements"
    ON public.classroom_announcements FOR SELECT
    USING (public.is_classroom_member(classroom_id));

DROP POLICY IF EXISTS "Teachers can create and manage announcements" ON public.classroom_announcements;
CREATE POLICY "Teachers can create and manage announcements"
    ON public.classroom_announcements FOR ALL
    USING (public.is_classroom_teacher(classroom_id));

-- Auxiliary Feature Tables
ALTER TABLE public.flashcards ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage own flashcards" ON public.flashcards;
CREATE POLICY "Users can manage own flashcards" ON public.flashcards
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.topic_progress ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage own topic progress" ON public.topic_progress;
CREATE POLICY "Users can manage own topic progress" ON public.topic_progress
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.exams ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage own exams" ON public.exams;
CREATE POLICY "Users can manage own exams" ON public.exams
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.feedback ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage own feedback" ON public.feedback;
CREATE POLICY "Users can manage own feedback" ON public.feedback
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.ai_feedback ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Authenticated users can submit ai feedback" ON public.ai_feedback;
CREATE POLICY "Authenticated users can submit ai feedback" ON public.ai_feedback
    FOR INSERT TO authenticated
    WITH CHECK (auth.role() = 'authenticated');

DROP POLICY IF EXISTS "Users can view own ai feedback" ON public.ai_feedback;
CREATE POLICY "Users can view own ai feedback" ON public.ai_feedback
    FOR SELECT TO authenticated
    USING (user_id IS NULL OR auth.uid() = user_id);

-- Phase 13 Academic Planner Tables
ALTER TABLE public.exam_goals ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage their own exam_goals" ON public.exam_goals;
CREATE POLICY "Users can manage their own exam_goals" ON public.exam_goals
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.academic_tasks ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage their own academic_tasks" ON public.academic_tasks;
CREATE POLICY "Users can manage their own academic_tasks" ON public.academic_tasks
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.timetable_entries ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage their own timetable_entries" ON public.timetable_entries;
CREATE POLICY "Users can manage their own timetable_entries" ON public.timetable_entries
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.academic_events ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage their own academic_events" ON public.academic_events;
CREATE POLICY "Users can manage their own academic_events" ON public.academic_events
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.study_sessions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage their own study_sessions" ON public.study_sessions;
CREATE POLICY "Users can manage their own study_sessions" ON public.study_sessions
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.attendance_records ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage their own attendance_records" ON public.attendance_records;
CREATE POLICY "Users can manage their own attendance_records" ON public.attendance_records
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

ALTER TABLE public.in_app_reminders ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage their own in_app_reminders" ON public.in_app_reminders;
CREATE POLICY "Users can manage their own in_app_reminders" ON public.in_app_reminders
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- ============================================================
-- 10. STORAGE BUCKET & POLICIES: study_materials
-- ============================================================
INSERT INTO storage.buckets (id, name, public)
VALUES ('study_materials', 'study_materials', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Users can read study materials" ON storage.objects;
DROP POLICY IF EXISTS "Users can upload study materials" ON storage.objects;
DROP POLICY IF EXISTS "Users can read own study materials" ON storage.objects;
DROP POLICY IF EXISTS "Users can update own study materials" ON storage.objects;
DROP POLICY IF EXISTS "Users can delete own study materials" ON storage.objects;
DROP POLICY IF EXISTS "Public access to study_materials" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated users upload study_materials" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated users update own study_materials" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated users delete own study_materials" ON storage.objects;

CREATE POLICY "Users can read study materials" ON storage.objects
    FOR SELECT TO authenticated
    USING (bucket_id = 'study_materials');

CREATE POLICY "Users can upload study materials" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'study_materials' AND (storage.foldername(name))[1] = auth.uid()::text);

CREATE POLICY "Users can update own study materials" ON storage.objects
    FOR UPDATE TO authenticated
    USING (bucket_id = 'study_materials' AND (storage.foldername(name))[1] = auth.uid()::text)
    WITH CHECK (bucket_id = 'study_materials' AND (storage.foldername(name))[1] = auth.uid()::text);

CREATE POLICY "Users can delete own study materials" ON storage.objects
    FOR DELETE TO authenticated
    USING (bucket_id = 'study_materials' AND (storage.foldername(name))[1] = auth.uid()::text);
