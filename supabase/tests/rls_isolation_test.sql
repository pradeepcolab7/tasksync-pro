-- ============================================================================
-- TaskSync Pro — PostgreSQL Row-Level Security (RLS) Isolation Test Suite
-- ============================================================================
-- Validates 3-user isolation:
--   User A: Workspace Owner
--   User B: Authorized Collaborator (Editor)
--   User C: Unauthorized External User
-- Run inside a rolled-back transaction against a migrated PostgreSQL instance.
-- ============================================================================

BEGIN;

-- Create 3 synthetic auth.users
INSERT INTO auth.users (id, email) VALUES
  ('11111111-1111-1111-1111-111111111111', 'user_a@tasksync.test'),
  ('22222222-2222-2222-2222-222222222222', 'user_b@tasksync.test'),
  ('33333333-3333-3333-3333-333333333333', 'user_c@tasksync.test')
ON CONFLICT (id) DO NOTHING;

-- Verify User A creates a shared workspace and invites User B
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true);

INSERT INTO public.workspaces (id, owner_id, name, workspace_type, is_personal)
VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'AI Research Lab', 'research_lab', FALSE);

INSERT INTO public.workspace_members (workspace_id, user_id, role) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'owner'),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'editor');

-- User A creates a shared task and a private task
INSERT INTO public.tasks (id, workspace_id, creator_id, title, visibility) VALUES
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Submit IEEE Manuscript', 'workspace'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Private Appraisal Notes', 'private');

-- Switch to User B (authorized editor): must see shared task, MUST NOT see private task
SELECT set_config('request.jwt.claim.sub', '22222222-2222-2222-2222-222222222222', true);
DO $$
DECLARE v_count INT;
BEGIN
  SELECT COUNT(*) INTO v_count FROM public.tasks WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1';
  IF v_count <> 1 THEN RAISE EXCEPTION 'FAIL: User B could not see shared task'; END IF;

  SELECT COUNT(*) INTO v_count FROM public.tasks WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2';
  IF v_count <> 0 THEN RAISE EXCEPTION 'FAIL: User B saw User A private task!'; END IF;
END $$;

-- Switch to User C (unauthorized external user): must see ZERO tasks and ZERO backup metadata
SELECT set_config('request.jwt.claim.sub', '33333333-3333-3333-3333-333333333333', true);
DO $$
DECLARE v_count INT;
BEGIN
  SELECT COUNT(*) INTO v_count FROM public.tasks WHERE workspace_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
  IF v_count <> 0 THEN RAISE EXCEPTION 'FAIL: User C accessed unauthorized workspace tasks!'; END IF;

  SELECT COUNT(*) INTO v_count FROM public.backup_metadata;
  IF v_count <> 0 THEN RAISE EXCEPTION 'FAIL: User C accessed backup_metadata!'; END IF;
END $$;

ROLLBACK;
