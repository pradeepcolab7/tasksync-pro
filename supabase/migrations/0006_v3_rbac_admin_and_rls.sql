-- ============================================================================
-- TaskSync Pro V3.0 — Migration 0006: RBAC, Admin Audit Logs, Auto-Provisioning & Stats RPC
-- ============================================================================

-- 1. user_roles (Backend-controlled authorization; never trust user metadata)
CREATE TABLE IF NOT EXISTS public.user_roles (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  role TEXT NOT NULL DEFAULT 'registered_user'
    CHECK (role IN ('super_admin', 'admin', 'registered_user')),
  is_suspended BOOLEAN NOT NULL DEFAULT FALSE,
  suspended_reason TEXT,
  suspended_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_user_roles_updated_at
  BEFORE UPDATE ON public.user_roles
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;

-- Users may read only their own role; no client INSERT/UPDATE/DELETE allowed.
DROP POLICY IF EXISTS "user_roles_select_own" ON public.user_roles;
CREATE POLICY "user_roles_select_own" ON public.user_roles
  FOR SELECT TO authenticated
  USING (auth.uid() = user_id);

-- 2. admin_audit_logs (Immutable security & administrative trail)
CREATE TABLE IF NOT EXISTS public.admin_audit_logs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  actor_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  action TEXT NOT NULL,
  target_user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_admin_audit_logs_created
  ON public.admin_audit_logs (created_at DESC);

ALTER TABLE public.admin_audit_logs ENABLE ROW LEVEL SECURITY;

-- 3. Security-definer helper functions
CREATE OR REPLACE FUNCTION public.has_admin_role(p_uid UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id = p_uid
      AND role IN ('super_admin', 'admin')
      AND is_suspended = FALSE
  );
$$;

CREATE OR REPLACE FUNCTION public.is_super_admin(p_uid UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id = p_uid
      AND role = 'super_admin'
      AND is_suspended = FALSE
  );
$$;

CREATE OR REPLACE FUNCTION public.is_active_account(p_uid UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT NOT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id = p_uid AND is_suspended = TRUE
  );
$$;

DROP POLICY IF EXISTS "admin_audit_logs_select_admin" ON public.admin_audit_logs;
CREATE POLICY "admin_audit_logs_select_admin" ON public.admin_audit_logs
  FOR SELECT TO authenticated
  USING (public.has_admin_role(auth.uid()));

-- 4. Auto-provision profile, role ('registered_user'), and personal workspace on signup
CREATE OR REPLACE FUNCTION public.handle_new_auth_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_name TEXT;
BEGIN
  v_name := COALESCE(NEW.raw_user_meta_data->>'full_name', '');

  INSERT INTO public.profiles (id, email, full_name)
  VALUES (NEW.id, COALESCE(NEW.email, ''), v_name)
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.user_roles (user_id, role)
  VALUES (NEW.id, 'registered_user')
  ON CONFLICT (user_id) DO NOTHING;

  INSERT INTO public.workspaces (owner_id, name, workspace_type, is_personal)
  SELECT NEW.id, 'Personal Workspace', 'personal', TRUE
  WHERE NOT EXISTS (
    SELECT 1 FROM public.workspaces WHERE owner_id = NEW.id AND is_personal = TRUE
  );

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_auth_user();

-- 5. Aggregate Platform Statistics RPC (no private user task descriptions/notes exposed)
CREATE OR REPLACE FUNCTION public.get_admin_platform_stats()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_total_users BIGINT;
  v_verified_users BIGINT;
  v_unverified_users BIGINT;
  v_suspended_users BIGINT;
  v_active_7d BIGINT;
  v_new_7d BIGINT;
  v_total_tasks BIGINT;
  v_completed_tasks BIGINT;
  v_total_projects BIGINT;
  v_total_focus BIGINT;
BEGIN
  IF NOT public.has_admin_role(auth.uid()) THEN
    RAISE EXCEPTION 'Forbidden: administrator role required';
  END IF;

  SELECT COUNT(*) INTO v_total_users FROM auth.users;
  SELECT COUNT(*) INTO v_verified_users FROM auth.users WHERE email_confirmed_at IS NOT NULL;
  SELECT COUNT(*) INTO v_unverified_users FROM auth.users WHERE email_confirmed_at IS NULL;
  SELECT COUNT(*) INTO v_suspended_users FROM public.user_roles WHERE is_suspended = TRUE;
  SELECT COUNT(*) INTO v_active_7d FROM auth.users WHERE last_sign_in_at >= NOW() - INTERVAL '7 days';
  SELECT COUNT(*) INTO v_new_7d FROM auth.users WHERE created_at >= NOW() - INTERVAL '7 days';
  SELECT COUNT(*) INTO v_total_tasks FROM public.tasks WHERE is_deleted = FALSE;
  SELECT COUNT(*) INTO v_completed_tasks FROM public.tasks WHERE is_deleted = FALSE AND status = 'completed';
  SELECT COUNT(*) INTO v_total_projects FROM public.projects WHERE is_deleted = FALSE;
  SELECT COUNT(*) INTO v_total_focus FROM public.focus_sessions;

  RETURN jsonb_build_object(
    'total_users', v_total_users,
    'verified_users', v_verified_users,
    'unverified_users', v_unverified_users,
    'suspended_users', v_suspended_users,
    'active_users_7d', v_active_7d,
    'new_registrations_7d', v_new_7d,
    'total_tasks', v_total_tasks,
    'completed_tasks', v_completed_tasks,
    'total_projects', v_total_projects,
    'total_focus_sessions', v_total_focus
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_admin_platform_stats() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_admin_platform_stats() TO authenticated;
