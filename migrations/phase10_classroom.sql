-- =============================================================================
-- Migration: Phase 10 - Digital Google-Classroom Style Collaboration Suite
-- Tables: classrooms, classroom_members, classroom_topics, classroom_items,
--         classroom_submissions, classroom_announcements
-- =============================================================================

-- 1. Classrooms Table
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

-- 2. Classroom Members (Roster)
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

-- 3. Classroom Topics (Syllabus Units / Modules)
CREATE TABLE IF NOT EXISTS public.classroom_topics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    classroom_id UUID NOT NULL REFERENCES public.classrooms(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    order_index INTEGER DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_classroom_topics_class ON public.classroom_topics(classroom_id);

-- 4. Classroom Items (Assignments, Materials, Quizzes, Questions)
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

-- 5. Classroom Submissions (Turn-in, AI analysis, teacher grade)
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

-- 6. Classroom Stream Announcements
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

-- =============================================================================
-- Row Level Security (RLS) Policies
-- =============================================================================

ALTER TABLE public.classrooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_topics ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom_announcements ENABLE ROW LEVEL SECURITY;

-- Helper function: check if authenticated user is a member of the classroom
CREATE OR REPLACE FUNCTION public.is_classroom_member(cid UUID)
RETURNS BOOLEAN AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM public.classroom_members
        WHERE classroom_id = cid AND user_id = auth.uid()
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Helper function: check if authenticated user is a teacher of the classroom
CREATE OR REPLACE FUNCTION public.is_classroom_teacher(cid UUID)
RETURNS BOOLEAN AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM public.classroom_members
        WHERE classroom_id = cid AND user_id = auth.uid() AND role = 'teacher'
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Classrooms Policies
CREATE POLICY "Users can view classrooms they are a member of"
    ON public.classrooms FOR SELECT
    USING (public.is_classroom_member(id) OR creator_id = auth.uid());

CREATE POLICY "Users can create classrooms"
    ON public.classrooms FOR INSERT
    WITH CHECK (auth.uid() = creator_id);

CREATE POLICY "Teachers can update their classrooms"
    ON public.classrooms FOR UPDATE
    USING (creator_id = auth.uid() OR public.is_classroom_teacher(id));

-- Classroom Members Policies
CREATE POLICY "Members can view other members in their classroom"
    ON public.classroom_members FOR SELECT
    USING (public.is_classroom_member(classroom_id));

CREATE POLICY "Authenticated users can join classrooms"
    ON public.classroom_members FOR INSERT
    WITH CHECK (auth.uid() = user_id);

-- Classroom Topics Policies
CREATE POLICY "Members can view classroom topics"
    ON public.classroom_topics FOR SELECT
    USING (public.is_classroom_member(classroom_id));

CREATE POLICY "Teachers can create and manage topics"
    ON public.classroom_topics FOR ALL
    USING (public.is_classroom_teacher(classroom_id));

-- Classroom Items Policies
CREATE POLICY "Members can view classroom items"
    ON public.classroom_items FOR SELECT
    USING (public.is_classroom_member(classroom_id));

CREATE POLICY "Teachers can create and edit items"
    ON public.classroom_items FOR ALL
    USING (public.is_classroom_teacher(classroom_id));

-- Classroom Submissions Policies
CREATE POLICY "Students can view and edit their own submissions"
    ON public.classroom_submissions FOR SELECT
    USING (student_id = auth.uid() OR public.is_classroom_teacher(classroom_id));

CREATE POLICY "Students can create and update their submissions"
    ON public.classroom_submissions FOR INSERT
    WITH CHECK (student_id = auth.uid());

CREATE POLICY "Students or teachers can update submissions"
    ON public.classroom_submissions FOR UPDATE
    USING (student_id = auth.uid() OR public.is_classroom_teacher(classroom_id));

-- Classroom Announcements Policies
CREATE POLICY "Members can view classroom announcements"
    ON public.classroom_announcements FOR SELECT
    USING (public.is_classroom_member(classroom_id));

CREATE POLICY "Teachers can create and manage announcements"
    ON public.classroom_announcements FOR ALL
    USING (public.is_classroom_teacher(classroom_id));
