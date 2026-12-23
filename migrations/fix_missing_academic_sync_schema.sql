-- ============================================================================
-- STUDY VAULT — Idempotent Sync Schema Patch
-- Fixes PostgREST errors observed on live device:
--   PGRST205: public.academic_periods / public.academic_subjects missing
--   PGRST204: folders.academic_period_id / materials.academic_period_id missing
--
-- Safe to run multiple times in Supabase SQL Editor.
-- ============================================================================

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
CREATE INDEX IF NOT EXISTS idx_academic_periods_user_updated
    ON public.academic_periods(user_id, updated_at);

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
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_academic_subjects_user_updated
    ON public.academic_subjects(user_id, updated_at);

ALTER TABLE public.folders
    ADD COLUMN IF NOT EXISTS academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL;

ALTER TABLE public.materials
    ADD COLUMN IF NOT EXISTS academic_period_id UUID REFERENCES public.academic_periods(id) ON DELETE SET NULL;

ALTER TABLE public.academic_periods ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.academic_subjects ENABLE ROW LEVEL SECURITY;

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
END $$;

-- Reload PostgREST schema cache immediately
NOTIFY pgrst, 'reload schema';
