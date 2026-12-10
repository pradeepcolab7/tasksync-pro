-- ============================================================================
-- TaskSync Pro — Migration 0003: Research Manuscripts & Academic Planning
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 32. manuscripts
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.manuscripts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  owner_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  project_id UUID REFERENCES public.projects(id) ON DELETE SET NULL,
  title TEXT NOT NULL CHECK (char_length(trim(title)) BETWEEN 1 AND 400),
  research_area TEXT DEFAULT '',
  manuscript_type TEXT NOT NULL DEFAULT 'journal_article' CHECK (
    manuscript_type IN ('journal_article', 'conference_paper', 'review_paper', 'book_chapter', 'preprint', 'patent_draft', 'thesis')
  ),
  status TEXT NOT NULL DEFAULT 'research_idea' CHECK (
    status IN (
      'research_idea', 'literature_review', 'dataset_collection', 'methodology_development',
      'implementation', 'experimental_evaluation', 'manuscript_writing', 'internal_review',
      'ready_for_submission', 'submitted', 'with_editor', 'under_review',
      'minor_revision', 'major_revision', 'resubmitted', 'accepted', 'published', 'rejected', 'withdrawn'
    )
  ),
  proposed_journal TEXT DEFAULT '',
  publisher TEXT DEFAULT '',
  journal_url TEXT DEFAULT '',
  indexing_info TEXT DEFAULT '',
  impact_factor DOUBLE PRECISION,
  impact_factor_year INTEGER,
  quartile TEXT CHECK (quartile IN ('Q1', 'Q2', 'Q3', 'Q4', NULL)),
  quartile_year INTEGER,
  manuscript_identifier TEXT DEFAULT '',
  doi TEXT DEFAULT '',
  submission_date DATE,
  revision_deadline DATE,
  acceptance_date DATE,
  publication_date DATE,
  cover_letter TEXT DEFAULT '',
  source_code_repo_url TEXT DEFAULT '',
  notes TEXT DEFAULT '',
  is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
  version BIGINT NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_manuscripts_ws ON public.manuscripts (workspace_id) WHERE is_deleted = FALSE;

CREATE TRIGGER trg_manuscripts_updated_at
  BEFORE UPDATE ON public.manuscripts
  FOR EACH ROW EXECUTE FUNCTION public.handle_version_and_updated_at();

-- ----------------------------------------------------------------------------
-- 33. manuscript_authors
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.manuscript_authors (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  manuscript_id UUID NOT NULL REFERENCES public.manuscripts(id) ON DELETE CASCADE,
  user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  full_name TEXT NOT NULL,
  email TEXT DEFAULT '',
  affiliation TEXT DEFAULT '',
  orcid TEXT DEFAULT '',
  author_order INTEGER NOT NULL DEFAULT 1,
  is_corresponding BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 34. manuscript_versions
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.manuscript_versions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  manuscript_id UUID NOT NULL REFERENCES public.manuscripts(id) ON DELETE CASCADE,
  uploaded_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  version_label TEXT NOT NULL,
  changelog TEXT DEFAULT '',
  attachment_id UUID REFERENCES public.attachments(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 35. reviewer_comments
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.reviewer_comments (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  manuscript_id UUID NOT NULL REFERENCES public.manuscripts(id) ON DELETE CASCADE,
  reviewer_label TEXT NOT NULL DEFAULT 'Reviewer 1',
  comment_text TEXT NOT NULL,
  author_response TEXT DEFAULT '',
  status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'in_progress', 'resolved', 'wont_fix')),
  assigned_to UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_reviewer_comments_updated_at
  BEFORE UPDATE ON public.reviewer_comments
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

-- ----------------------------------------------------------------------------
-- 36. research_datasets & 37. research_experiments
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.research_datasets (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  owner_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT DEFAULT '',
  source_url TEXT DEFAULT '',
  license TEXT DEFAULT '',
  version_tag TEXT DEFAULT 'v1.0',
  size_description TEXT DEFAULT '',
  checksum TEXT DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_research_datasets_updated_at
  BEFORE UPDATE ON public.research_datasets
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TABLE IF NOT EXISTS public.research_experiments (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  manuscript_id UUID REFERENCES public.manuscripts(id) ON DELETE SET NULL,
  dataset_id UUID REFERENCES public.research_datasets(id) ON DELETE SET NULL,
  researcher_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  model_name TEXT NOT NULL,
  dataset_name TEXT NOT NULL,
  random_seed INTEGER,
  hyperparameters JSONB NOT NULL DEFAULT '{}'::jsonb,
  hardware TEXT DEFAULT '',
  metrics JSONB NOT NULL DEFAULT '{}'::jsonb,
  output_location TEXT DEFAULT '',
  reproducibility_notes TEXT DEFAULT '',
  status TEXT NOT NULL DEFAULT 'planned' CHECK (status IN ('planned', 'running', 'completed', 'failed')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_research_experiments_updated_at
  BEFORE UPDATE ON public.research_experiments
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

-- ----------------------------------------------------------------------------
-- 38. publications, 39. research_grants, 40. conferences
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.publications (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  manuscript_id UUID REFERENCES public.manuscripts(id) ON DELETE SET NULL,
  title TEXT NOT NULL,
  venue TEXT NOT NULL,
  publication_type TEXT NOT NULL DEFAULT 'journal' CHECK (publication_type IN ('journal', 'conference', 'book', 'patent', 'preprint')),
  year INTEGER NOT NULL,
  doi TEXT DEFAULT '',
  citation_count INTEGER NOT NULL DEFAULT 0,
  bibtex TEXT DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.research_grants (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  pi_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  funding_agency TEXT NOT NULL,
  grant_number TEXT DEFAULT '',
  amount_currency TEXT NOT NULL DEFAULT 'INR',
  amount_value NUMERIC(14, 2),
  submission_deadline DATE,
  start_date DATE,
  end_date DATE,
  status TEXT NOT NULL DEFAULT 'preparing' CHECK (status IN ('preparing', 'submitted', 'under_review', 'awarded', 'rejected', 'completed')),
  notes TEXT DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_research_grants_updated_at
  BEFORE UPDATE ON public.research_grants
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TABLE IF NOT EXISTS public.conferences (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  acronym TEXT DEFAULT '',
  location TEXT DEFAULT '',
  website_url TEXT DEFAULT '',
  abstract_deadline DATE,
  paper_deadline DATE,
  notification_date DATE,
  camera_ready_date DATE,
  conference_start DATE,
  conference_end DATE,
  submission_status TEXT NOT NULL DEFAULT 'tracking' CHECK (submission_status IN ('tracking', 'preparing', 'submitted', 'accepted', 'rejected', 'attended')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 41. academic_sessions, 42. subjects, 43. teaching_plans, 44. lecture_schedules, 45. student_projects
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.academic_sessions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  semester TEXT NOT NULL,
  department TEXT DEFAULT '',
  start_date DATE NOT NULL,
  end_date DATE NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.subjects (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  session_id UUID REFERENCES public.academic_sessions(id) ON DELETE SET NULL,
  code TEXT NOT NULL,
  title TEXT NOT NULL,
  class_section TEXT DEFAULT '',
  credits INTEGER DEFAULT 3,
  course_outcomes JSONB NOT NULL DEFAULT '[]'::jsonb,
  syllabus_coverage_pct INTEGER NOT NULL DEFAULT 0 CHECK (syllabus_coverage_pct BETWEEN 0 AND 100),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_subjects_updated_at
  BEFORE UPDATE ON public.subjects
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TABLE IF NOT EXISTS public.teaching_plans (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  subject_id UUID NOT NULL REFERENCES public.subjects(id) ON DELETE CASCADE,
  unit_number INTEGER NOT NULL DEFAULT 1,
  topic TEXT NOT NULL,
  planned_date DATE,
  actual_date DATE,
  is_covered BOOLEAN NOT NULL DEFAULT FALSE,
  lecture_notes TEXT DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.lecture_schedules (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  subject_id UUID NOT NULL REFERENCES public.subjects(id) ON DELETE CASCADE,
  session_type TEXT NOT NULL DEFAULT 'lecture' CHECK (session_type IN ('lecture', 'lab', 'tutorial', 'exam_duty', 'evaluation')),
  day_of_week INTEGER NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
  start_time TEXT NOT NULL,
  end_time TEXT NOT NULL,
  room TEXT DEFAULT '',
  calendar_event_id UUID REFERENCES public.calendar_events(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.student_projects (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  workspace_id UUID NOT NULL REFERENCES public.workspaces(id) ON DELETE CASCADE,
  supervisor_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  team_members JSONB NOT NULL DEFAULT '[]'::jsonb,
  milestones JSONB NOT NULL DEFAULT '[]'::jsonb,
  next_review_date DATE,
  deliverables TEXT DEFAULT '',
  progress_pct INTEGER NOT NULL DEFAULT 0 CHECK (progress_pct BETWEEN 0 AND 100),
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('proposed', 'active', 'under_review', 'completed')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_student_projects_updated_at
  BEFORE UPDATE ON public.student_projects
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();
