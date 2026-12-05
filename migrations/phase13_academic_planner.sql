-- ============================================================
-- STUDY VAULT — PHASE 13 STUDENT ACADEMIC PLANNER MIGRATION
-- Extends academic structure, subjects, exam goals, flashcards
-- and adds Tasks, Timetable, Calendar Events, Study Sessions,
-- Attendance Records, and In-App Reminders tables.
-- ============================================================

-- 1. Extend academic_structures
ALTER TABLE IF EXISTS public.academic_structures
    ADD COLUMN IF NOT EXISTS education_level TEXT,
    ADD COLUMN IF NOT EXISTS daily_study_goal_minutes INTEGER DEFAULT 120,
    ADD COLUMN IF NOT EXISTS study_preferences_json TEXT;

-- 2. Extend academic_subjects
ALTER TABLE IF EXISTS public.academic_subjects
    ADD COLUMN IF NOT EXISTS teacher_name TEXT,
    ADD COLUMN IF NOT EXISTS room TEXT,
    ADD COLUMN IF NOT EXISTS color_hex TEXT,
    ADD COLUMN IF NOT EXISTS target_attendance_percent INTEGER DEFAULT 75,
    ADD COLUMN IF NOT EXISTS credits INTEGER DEFAULT 0;

-- 3. Create / Extend exam_goals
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
    ADD COLUMN IF NOT EXISTS is_completed BOOLEAN DEFAULT false,
    ADD COLUMN IF NOT EXISTS completed_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS reminder_days_before INTEGER DEFAULT 3,
    ADD COLUMN IF NOT EXISTS notes TEXT;

CREATE INDEX IF NOT EXISTS idx_exam_goals_user_date ON public.exam_goals(user_id, target_date);

-- 4. Extend flashcards for SM-2 spaced repetition persistence
ALTER TABLE IF EXISTS public.flashcards
    ADD COLUMN IF NOT EXISTS next_review_date TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS interval_days INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS repetitions INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS ease_factor DOUBLE PRECISION DEFAULT 2.5;

-- 5. Academic Tasks & Assignments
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

-- 6. Timetable Entries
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

-- 7. Academic Calendar Events & Holidays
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

-- 8. Study & Pomodoro Focus Sessions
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

-- 9. Subject Attendance Records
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

-- 10. In-App Reminders Center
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

-- 11. Row Level Security Policies
ALTER TABLE public.exam_goals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.academic_tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.timetable_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.academic_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.in_app_reminders ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can manage their own exam_goals" ON public.exam_goals;
CREATE POLICY "Users can manage their own exam_goals"
    ON public.exam_goals FOR ALL
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can manage their own academic_tasks" ON public.academic_tasks;
CREATE POLICY "Users can manage their own academic_tasks"
    ON public.academic_tasks FOR ALL
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can manage their own timetable_entries" ON public.timetable_entries;
CREATE POLICY "Users can manage their own timetable_entries"
    ON public.timetable_entries FOR ALL
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can manage their own academic_events" ON public.academic_events;
CREATE POLICY "Users can manage their own academic_events"
    ON public.academic_events FOR ALL
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can manage their own study_sessions" ON public.study_sessions;
CREATE POLICY "Users can manage their own study_sessions"
    ON public.study_sessions FOR ALL
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can manage their own attendance_records" ON public.attendance_records;
CREATE POLICY "Users can manage their own attendance_records"
    ON public.attendance_records FOR ALL
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can manage their own in_app_reminders" ON public.in_app_reminders;
CREATE POLICY "Users can manage their own in_app_reminders"
    ON public.in_app_reminders FOR ALL
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);
