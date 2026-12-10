-- ============================================================================
-- TaskSync Pro — Migration 0004: Notifications, Sync, Backups, Releases, AI Logs & RLS
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 46. notifications & 47. notification_preferences
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.notifications (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  notification_type TEXT NOT NULL DEFAULT 'general' CHECK (
    notification_type IN ('task_assigned', 'task_due', 'mention', 'comment', 'workspace_invite', 'reminder', 'briefing', 'backup', 'system', 'general')
  ),
  entity_type TEXT,
  entity_id UUID,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  read_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_notifications_user_unread ON public.notifications (user_id, is_read, created_at DESC);

CREATE TABLE IF NOT EXISTS public.notification_preferences (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL UNIQUE REFERENCES public.profiles(id) ON DELETE CASCADE,
  morning_briefing_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  morning_briefing_time TEXT NOT NULL DEFAULT '08:00',
  evening_summary_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  evening_summary_time TEXT NOT NULL DEFAULT '20:00',
  overdue_alerts_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  assignment_alerts_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  mention_alerts_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  quiet_hours_start TEXT DEFAULT '22:30',
  quiet_hours_end TEXT DEFAULT '07:00',
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_notification_preferences_updated_at
  BEFORE UPDATE ON public.notification_preferences
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

-- ----------------------------------------------------------------------------
-- 48. activity_logs
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.activity_logs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
  actor_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  entity_type TEXT NOT NULL,
  entity_id UUID,
  action TEXT NOT NULL,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_activity_logs_ws ON public.activity_logs (workspace_id, created_at DESC);

-- ----------------------------------------------------------------------------
-- 49. synchronization_operations (Idempotent Outbox & Conflict Log)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.synchronization_operations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  client_op_id TEXT NOT NULL UNIQUE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  workspace_id UUID REFERENCES public.workspaces(id) ON DELETE CASCADE,
  entity_type TEXT NOT NULL,
  entity_id UUID NOT NULL,
  operation TEXT NOT NULL CHECK (operation IN ('create', 'update', 'delete')),
  base_version BIGINT,
  applied_version BIGINT,
  status TEXT NOT NULL DEFAULT 'applied' CHECK (status IN ('applied', 'conflict', 'rejected')),
  conflict_payload JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 50. backup_metadata & 51. backup_jobs (Privileged / Service-role managed)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.backup_metadata (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  backup_type TEXT NOT NULL CHECK (backup_type IN ('daily', 'weekly', 'monthly', 'incremental', 'manual')),
  repository_path TEXT NOT NULL,
  manifest_sha256 TEXT NOT NULL,
  encryption_algorithm TEXT NOT NULL DEFAULT 'AES-256-GCM',
  key_version TEXT NOT NULL DEFAULT 'v1',
  schema_version TEXT NOT NULL,
  record_counts JSONB NOT NULL DEFAULT '{}'::jsonb,
  attachment_coverage_warning TEXT,
  status TEXT NOT NULL DEFAULT 'completed' CHECK (status IN ('running', 'completed', 'failed', 'verified')),
  started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  completed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.backup_jobs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  triggered_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  job_type TEXT NOT NULL CHECK (job_type IN ('backup', 'restore_dry_run', 'restore_staging', 'verify')),
  status TEXT NOT NULL DEFAULT 'queued' CHECK (status IN ('queued', 'running', 'completed', 'failed')),
  backup_metadata_id UUID REFERENCES public.backup_metadata(id) ON DELETE SET NULL,
  log_summary TEXT DEFAULT '',
  error_message TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_backup_jobs_updated_at
  BEFORE UPDATE ON public.backup_jobs
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

-- ----------------------------------------------------------------------------
-- 52. app_releases (APK Update Manifests)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.app_releases (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  version_name TEXT NOT NULL,
  version_code INTEGER NOT NULL UNIQUE,
  minimum_supported_code INTEGER NOT NULL DEFAULT 1,
  is_required BOOLEAN NOT NULL DEFAULT FALSE,
  release_notes TEXT NOT NULL DEFAULT '',
  apk_size_bytes BIGINT NOT NULL,
  apk_sha256 TEXT NOT NULL,
  download_url TEXT NOT NULL,
  released_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  is_active BOOLEAN NOT NULL DEFAULT TRUE
);

-- ----------------------------------------------------------------------------
-- 53. ai_usage_logs
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.ai_usage_logs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  provider TEXT NOT NULL,
  model_name TEXT NOT NULL,
  feature_name TEXT NOT NULL,
  prompt_tokens INTEGER NOT NULL DEFAULT 0,
  completion_tokens INTEGER NOT NULL DEFAULT 0,
  estimated_cost_usd NUMERIC(10, 6) NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ai_usage_user_day ON public.ai_usage_logs (user_id, created_at);

-- ============================================================================
-- Auth Bootstrap Trigger: Auto-create Profile, Settings, Notification Prefs, Personal Workspace
-- ============================================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_ws_id UUID;
  v_cal_id UUID;
BEGIN
  INSERT INTO public.profiles (id, email, full_name)
  VALUES (
    NEW.id,
    COALESCE(NEW.email, ''),
    COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(COALESCE(NEW.email, 'User'), '@', 1))
  )
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.user_settings (user_id) VALUES (NEW.id) ON CONFLICT (user_id) DO NOTHING;
  INSERT INTO public.notification_preferences (user_id) VALUES (NEW.id) ON CONFLICT (user_id) DO NOTHING;

  INSERT INTO public.workspaces (owner_id, name, description, workspace_type, is_personal)
  VALUES (NEW.id, 'Personal Workspace', 'Private personal productivity workspace', 'personal', TRUE)
  RETURNING id INTO v_ws_id;

  INSERT INTO public.workspace_members (workspace_id, user_id, role, invited_by)
  VALUES (v_ws_id, NEW.id, 'owner', NEW.id);

  INSERT INTO public.calendars (workspace_id, owner_id, name, is_private, is_default)
  VALUES (v_ws_id, NEW.id, 'Personal Calendar', TRUE, TRUE)
  RETURNING id INTO v_cal_id;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============================================================================
-- Helper Security Functions for Row-Level Security (RLS)
-- ============================================================================
CREATE OR REPLACE FUNCTION public.is_workspace_member(p_workspace_id UUID, p_user_id UUID DEFAULT auth.uid())
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.workspace_members wm
    WHERE wm.workspace_id = p_workspace_id
      AND wm.user_id = p_user_id
  );
$$;

CREATE OR REPLACE FUNCTION public.has_workspace_role(p_workspace_id UUID, p_roles TEXT[], p_user_id UUID DEFAULT auth.uid())
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.workspace_members wm
    WHERE wm.workspace_id = p_workspace_id
      AND wm.user_id = p_user_id
      AND wm.role = ANY(p_roles)
  );
$$;

-- ============================================================================
-- Enable Row-Level Security on ALL Tables
-- ============================================================================
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workspaces ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workspace_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.workspace_invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.recurrence_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.task_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subtasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.task_dependencies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.task_checklists ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.task_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tags ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.task_tags ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reminders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.calendars ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.calendar_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_attendees ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.calendar_integrations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.note_versions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attachments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.habits ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.habit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.goals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.goal_milestones ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.focus_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.manuscripts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.manuscript_authors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.manuscript_versions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reviewer_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.research_datasets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.research_experiments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.publications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.research_grants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.academic_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subjects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.teaching_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lecture_schedules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notification_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.activity_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.synchronization_operations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.backup_metadata ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.backup_jobs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_releases ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_usage_logs ENABLE ROW LEVEL SECURITY;

-- ----------------------------------------------------------------------------
-- RLS Policies: User-owned tables
-- ----------------------------------------------------------------------------
CREATE POLICY "profiles_select_self_or_coworker" ON public.profiles FOR SELECT USING (
  id = auth.uid() OR EXISTS (
    SELECT 1 FROM public.workspace_members wm1
    JOIN public.workspace_members wm2 ON wm1.workspace_id = wm2.workspace_id
    WHERE wm1.user_id = auth.uid() AND wm2.user_id = profiles.id
  )
);
CREATE POLICY "profiles_update_self" ON public.profiles FOR UPDATE USING (id = auth.uid()) WITH CHECK (id = auth.uid());

CREATE POLICY "user_settings_own" ON public.user_settings FOR ALL USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "devices_own" ON public.devices FOR ALL USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "calendar_integrations_own" ON public.calendar_integrations FOR ALL USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "notifications_own" ON public.notifications FOR ALL USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "notification_prefs_own" ON public.notification_preferences FOR ALL USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "sync_ops_own" ON public.synchronization_operations FOR ALL USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "ai_usage_own" ON public.ai_usage_logs FOR SELECT USING (user_id = auth.uid());

-- Workspaces & Members
CREATE POLICY "workspaces_select_member" ON public.workspaces FOR SELECT USING (public.is_workspace_member(id));
CREATE POLICY "workspaces_insert_auth" ON public.workspaces FOR INSERT WITH CHECK (owner_id = auth.uid());
CREATE POLICY "workspaces_update_owner_admin" ON public.workspaces FOR UPDATE USING (public.has_workspace_role(id, ARRAY['owner', 'admin']));
CREATE POLICY "workspaces_delete_owner" ON public.workspaces FOR DELETE USING (owner_id = auth.uid() AND is_personal = FALSE);

CREATE POLICY "workspace_members_select" ON public.workspace_members FOR SELECT USING (public.is_workspace_member(workspace_id));
CREATE POLICY "workspace_members_manage" ON public.workspace_members FOR ALL USING (public.has_workspace_role(workspace_id, ARRAY['owner', 'admin']));

CREATE POLICY "workspace_invitations_manage" ON public.workspace_invitations FOR ALL USING (public.has_workspace_role(workspace_id, ARRAY['owner', 'admin']));

-- Tasks (respecting visibility: private -> creator only; workspace -> any member; assigned_only -> creator or assignee)
CREATE POLICY "tasks_select" ON public.tasks FOR SELECT USING (
  public.is_workspace_member(workspace_id) AND (
    visibility = 'workspace'
    OR creator_id = auth.uid()
    OR (visibility = 'assigned_only' AND EXISTS (SELECT 1 FROM public.task_assignments ta WHERE ta.task_id = tasks.id AND ta.user_id = auth.uid()))
  )
);
CREATE POLICY "tasks_insert" ON public.tasks FOR INSERT WITH CHECK (
  public.has_workspace_role(workspace_id, ARRAY['owner', 'admin', 'editor', 'member']) AND creator_id = auth.uid()
);
CREATE POLICY "tasks_update" ON public.tasks FOR UPDATE USING (
  public.has_workspace_role(workspace_id, ARRAY['owner', 'admin', 'editor'])
  OR creator_id = auth.uid()
  OR (public.has_workspace_role(workspace_id, ARRAY['member']) AND EXISTS (SELECT 1 FROM public.task_assignments ta WHERE ta.task_id = tasks.id AND ta.user_id = auth.uid()))
);
CREATE POLICY "tasks_delete" ON public.tasks FOR DELETE USING (
  public.has_workspace_role(workspace_id, ARRAY['owner', 'admin']) OR creator_id = auth.uid()
);

-- Generic Workspace-Scoped Policies for Remaining Workspace Tables
CREATE POLICY "categories_ws" ON public.categories FOR ALL USING (public.is_workspace_member(workspace_id)) WITH CHECK (public.has_workspace_role(workspace_id, ARRAY['owner','admin','editor','member']));
CREATE POLICY "projects_ws_select" ON public.projects FOR SELECT USING (public.is_workspace_member(workspace_id));
CREATE POLICY "projects_ws_write" ON public.projects FOR ALL USING (public.has_workspace_role(workspace_id, ARRAY['owner','admin','editor']));
CREATE POLICY "project_members_ws" ON public.project_members FOR ALL USING (EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id AND public.is_workspace_member(p.workspace_id)));
CREATE POLICY "recurrence_ws" ON public.recurrence_rules FOR ALL USING (public.is_workspace_member(workspace_id));
CREATE POLICY "task_assignments_ws" ON public.task_assignments FOR ALL USING (EXISTS (SELECT 1 FROM public.tasks t WHERE t.id = task_id AND public.is_workspace_member(t.workspace_id)));
CREATE POLICY "subtasks_ws" ON public.subtasks FOR ALL USING (EXISTS (SELECT 1 FROM public.tasks t WHERE t.id = task_id AND public.is_workspace_member(t.workspace_id)));
CREATE POLICY "task_deps_ws" ON public.task_dependencies FOR ALL USING (EXISTS (SELECT 1 FROM public.tasks t WHERE t.id = task_id AND public.is_workspace_member(t.workspace_id)));
CREATE POLICY "task_checklists_ws" ON public.task_checklists FOR ALL USING (EXISTS (SELECT 1 FROM public.tasks t WHERE t.id = task_id AND public.is_workspace_member(t.workspace_id)));
CREATE POLICY "task_comments_ws" ON public.task_comments FOR ALL USING (EXISTS (SELECT 1 FROM public.tasks t WHERE t.id = task_id AND public.is_workspace_member(t.workspace_id)));
CREATE POLICY "tags_ws" ON public.tags FOR ALL USING (public.is_workspace_member(workspace_id));
CREATE POLICY "task_tags_ws" ON public.task_tags FOR ALL USING (EXISTS (SELECT 1 FROM public.tasks t WHERE t.id = task_id AND public.is_workspace_member(t.workspace_id)));
CREATE POLICY "reminders_own" ON public.reminders FOR ALL USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

-- Calendars & Events
CREATE POLICY "calendars_select" ON public.calendars FOR SELECT USING (public.is_workspace_member(workspace_id) AND (NOT is_private OR owner_id = auth.uid()));
CREATE POLICY "calendars_write" ON public.calendars FOR ALL USING (owner_id = auth.uid() OR public.has_workspace_role(workspace_id, ARRAY['owner','admin']));
CREATE POLICY "calendar_events_select" ON public.calendar_events FOR SELECT USING (public.is_workspace_member(workspace_id) AND (NOT is_private OR creator_id = auth.uid()));
CREATE POLICY "calendar_events_write" ON public.calendar_events FOR ALL USING (public.has_workspace_role(workspace_id, ARRAY['owner','admin','editor','member']));
CREATE POLICY "event_attendees_ws" ON public.event_attendees FOR ALL USING (EXISTS (SELECT 1 FROM public.calendar_events e WHERE e.id = event_id AND public.is_workspace_member(e.workspace_id)));

-- Notes & Attachments
CREATE POLICY "notes_select" ON public.notes FOR SELECT USING (public.is_workspace_member(workspace_id) AND (is_shared OR author_id = auth.uid()));
CREATE POLICY "notes_write" ON public.notes FOR ALL USING (author_id = auth.uid() OR (is_shared AND public.has_workspace_role(workspace_id, ARRAY['owner','admin','editor'])));
CREATE POLICY "note_versions_select" ON public.note_versions FOR SELECT USING (EXISTS (SELECT 1 FROM public.notes n WHERE n.id = note_id AND public.is_workspace_member(n.workspace_id)));
CREATE POLICY "attachments_ws" ON public.attachments FOR ALL USING (public.is_workspace_member(workspace_id));

-- Habits, Goals, Focus
CREATE POLICY "habits_select" ON public.habits FOR SELECT USING (owner_id = auth.uid() OR (NOT is_private AND public.is_workspace_member(workspace_id)));
CREATE POLICY "habits_write" ON public.habits FOR ALL USING (owner_id = auth.uid());
CREATE POLICY "habit_logs_own" ON public.habit_logs FOR ALL USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "goals_select" ON public.goals FOR SELECT USING (owner_id = auth.uid() OR (NOT is_private AND public.is_workspace_member(workspace_id)));
CREATE POLICY "goals_write" ON public.goals FOR ALL USING (owner_id = auth.uid());
CREATE POLICY "goal_milestones_select" ON public.goal_milestones FOR ALL USING (EXISTS (SELECT 1 FROM public.goals g WHERE g.id = goal_id AND (g.owner_id = auth.uid() OR (NOT g.is_private AND public.is_workspace_member(g.workspace_id)))));
CREATE POLICY "focus_sessions_own" ON public.focus_sessions FOR ALL USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

-- Research & Academics
CREATE POLICY "manuscripts_ws" ON public.manuscripts FOR ALL USING (public.is_workspace_member(workspace_id));
CREATE POLICY "manuscript_authors_ws" ON public.manuscript_authors FOR ALL USING (EXISTS (SELECT 1 FROM public.manuscripts m WHERE m.id = manuscript_id AND public.is_workspace_member(m.workspace_id)));
CREATE POLICY "manuscript_versions_ws" ON public.manuscript_versions FOR ALL USING (EXISTS (SELECT 1 FROM public.manuscripts m WHERE m.id = manuscript_id AND public.is_workspace_member(m.workspace_id)));
CREATE POLICY "reviewer_comments_ws" ON public.reviewer_comments FOR ALL USING (EXISTS (SELECT 1 FROM public.manuscripts m WHERE m.id = manuscript_id AND public.is_workspace_member(m.workspace_id)));
CREATE POLICY "research_datasets_ws" ON public.research_datasets FOR ALL USING (public.is_workspace_member(workspace_id));
CREATE POLICY "research_experiments_ws" ON public.research_experiments FOR ALL USING (public.is_workspace_member(workspace_id));
CREATE POLICY "publications_ws" ON public.publications FOR ALL USING (public.is_workspace_member(workspace_id));
CREATE POLICY "research_grants_ws" ON public.research_grants FOR ALL USING (public.is_workspace_member(workspace_id));
CREATE POLICY "conferences_ws" ON public.conferences FOR ALL USING (public.is_workspace_member(workspace_id));
CREATE POLICY "academic_sessions_ws" ON public.academic_sessions FOR ALL USING (public.is_workspace_member(workspace_id));
CREATE POLICY "subjects_ws" ON public.subjects FOR ALL USING (public.is_workspace_member(workspace_id));
CREATE POLICY "teaching_plans_ws" ON public.teaching_plans FOR ALL USING (EXISTS (SELECT 1 FROM public.subjects s WHERE s.id = subject_id AND public.is_workspace_member(s.workspace_id)));
CREATE POLICY "lecture_schedules_ws" ON public.lecture_schedules FOR ALL USING (EXISTS (SELECT 1 FROM public.subjects s WHERE s.id = subject_id AND public.is_workspace_member(s.workspace_id)));
CREATE POLICY "student_projects_ws" ON public.student_projects FOR ALL USING (public.is_workspace_member(workspace_id));

-- Activity Logs, App Releases & Backups
CREATE POLICY "activity_logs_ws" ON public.activity_logs FOR SELECT USING (public.is_workspace_member(workspace_id));
CREATE POLICY "app_releases_read_auth" ON public.app_releases FOR SELECT USING (auth.role() = 'authenticated' AND is_active = TRUE);
-- Backup metadata & jobs: NO normal member access (only service_role bypasses RLS)
CREATE POLICY "backup_metadata_deny_all_users" ON public.backup_metadata FOR SELECT USING (FALSE);
CREATE POLICY "backup_jobs_deny_all_users" ON public.backup_jobs FOR SELECT USING (FALSE);
