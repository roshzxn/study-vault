-- ============================================================================
-- STUDY VAULT — Planner & Classrooms Multi-Device Sync Schema Patch
-- Creates missing planner sync tables (academic_tasks, academic_events) and
-- extends existing classrooms tables with user_id, Google Classroom metadata,
-- JSONB/status compatibility, soft-delete columns, and owner RLS policies.
--
-- Safe & idempotent — run once in Supabase SQL Editor.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Academic Tasks (assignments, deadlines, checklists)
CREATE TABLE IF NOT EXISTS public.academic_tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    workspace_id UUID,
    academic_period_id UUID,
    subject_id UUID,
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
    deleted_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_academic_tasks_user_updated
    ON public.academic_tasks(user_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_academic_tasks_user_due
    ON public.academic_tasks(user_id, due_date);

-- 2. Academic Events (Calendar milestones & Google Classroom due dates)
CREATE TABLE IF NOT EXISTS public.academic_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    workspace_id UUID,
    academic_period_id UUID,
    subject_id UUID,
    title TEXT NOT NULL,
    event_type TEXT NOT NULL DEFAULT 'event',
    start_date TIMESTAMPTZ NOT NULL,
    end_date TIMESTAMPTZ,
    is_all_day BOOLEAN DEFAULT true,
    reminder_at TIMESTAMPTZ,
    color_hex TEXT,
    notes TEXT,
    external_id TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);
ALTER TABLE IF EXISTS public.academic_events
    ADD COLUMN IF NOT EXISTS external_id TEXT,
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now();
CREATE INDEX IF NOT EXISTS idx_academic_events_user_updated
    ON public.academic_events(user_id, updated_at);

-- 3. Classrooms (add owner user_id + Google Classroom fields + per-user code uniqueness)
ALTER TABLE IF EXISTS public.classrooms DROP CONSTRAINT IF EXISTS classrooms_code_key;
ALTER TABLE IF EXISTS public.classrooms
    ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS source TEXT DEFAULT 'local',
    ADD COLUMN IF NOT EXISTS external_id TEXT,
    ADD COLUMN IF NOT EXISTS external_url TEXT,
    ADD COLUMN IF NOT EXISTS google_account_email TEXT,
    ADD COLUMN IF NOT EXISTS last_synced_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;
UPDATE public.classrooms SET user_id = creator_id WHERE user_id IS NULL AND creator_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_classrooms_user_updated
    ON public.classrooms(user_id, updated_at);
CREATE UNIQUE INDEX IF NOT EXISTS uq_classrooms_user_code
    ON public.classrooms(user_id, code) WHERE user_id IS NOT NULL;

-- 4. Classroom Topics
ALTER TABLE IF EXISTS public.classroom_topics
    ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS external_id TEXT,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;
UPDATE public.classroom_topics ct
    SET user_id = c.user_id
    FROM public.classrooms c
    WHERE ct.classroom_id = c.id AND ct.user_id IS NULL;
CREATE INDEX IF NOT EXISTS idx_classroom_topics_user_updated
    ON public.classroom_topics(user_id, updated_at);

-- 5. Classroom Items
ALTER TABLE IF EXISTS public.classroom_items
    ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS external_id TEXT,
    ADD COLUMN IF NOT EXISTS external_url TEXT,
    ADD COLUMN IF NOT EXISTS attachments_json JSONB,
    ADD COLUMN IF NOT EXISTS state TEXT DEFAULT 'PUBLISHED',
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;
UPDATE public.classroom_items SET user_id = creator_id WHERE user_id IS NULL AND creator_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_classroom_items_user_updated
    ON public.classroom_items(user_id, updated_at);

-- 6. Classroom Submissions (expand status CHECK for turnedIn / missing)
ALTER TABLE IF EXISTS public.classroom_submissions
    DROP CONSTRAINT IF EXISTS classroom_submissions_status_check;
ALTER TABLE IF EXISTS public.classroom_submissions
    ADD CONSTRAINT classroom_submissions_status_check
    CHECK (status IN ('assigned', 'submitted', 'turnedIn', 'turned_in', 'graded', 'returned', 'late', 'missing'));
ALTER TABLE IF EXISTS public.classroom_submissions
    ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS external_id TEXT,
    ADD COLUMN IF NOT EXISTS external_state TEXT,
    ADD COLUMN IF NOT EXISTS late BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS alternate_link TEXT,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;
UPDATE public.classroom_submissions SET user_id = student_id WHERE user_id IS NULL AND student_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_classroom_submissions_user_updated
    ON public.classroom_submissions(user_id, updated_at);

-- 7. Classroom Announcements
ALTER TABLE IF EXISTS public.classroom_announcements
    ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS external_id TEXT,
    ADD COLUMN IF NOT EXISTS external_url TEXT,
    ADD COLUMN IF NOT EXISTS attachments_json JSONB,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;
UPDATE public.classroom_announcements SET user_id = author_id WHERE user_id IS NULL AND author_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_classroom_announcements_user_updated
    ON public.classroom_announcements(user_id, updated_at);

-- 8. Row Level Security Policies (idempotent owner-scoped sync policies)
ALTER TABLE public.academic_tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.academic_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classrooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_topics ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_announcements ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE
    t TEXT;
    pol_name TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'academic_tasks',
        'academic_events',
        'classrooms',
        'classroom_topics',
        'classroom_items',
        'classroom_submissions',
        'classroom_announcements'
    ]
    LOOP
        pol_name := 'Users sync own ' || t;
        IF NOT EXISTS (
            SELECT 1 FROM pg_policies
            WHERE schemaname = 'public' AND tablename = t AND policyname = pol_name
        ) THEN
            EXECUTE format(
                'CREATE POLICY %I ON public.%I FOR ALL USING (auth.uid()::text = user_id::text) WITH CHECK (auth.uid()::text = user_id::text)',
                pol_name,
                t
            );
        END IF;
    END LOOP;
END $$;

-- Reload PostgREST schema cache immediately
NOTIFY pgrst, 'reload schema';
