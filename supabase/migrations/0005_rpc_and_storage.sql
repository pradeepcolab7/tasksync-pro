-- ============================================================================
-- TaskSync Pro — Migration 0005: RPCs, Storage Buckets & Integrity Triggers
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Private Storage Bucket for Attachments
-- ----------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'private-attachments',
  'private-attachments',
  FALSE,
  52428800,
  ARRAY[
    'application/pdf',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'text/plain',
    'text/csv',
    'image/png',
    'image/jpeg',
    'application/zip'
  ]
)
ON CONFLICT (id) DO NOTHING;

-- Storage RLS: Only workspace members can read/upload/delete objects in {workspace_id}/...
CREATE POLICY "storage_attachments_select" ON storage.objects FOR SELECT USING (
  bucket_id = 'private-attachments'
  AND auth.role() = 'authenticated'
  AND public.is_workspace_member((string_to_array(name, '/'))[1]::uuid)
);

CREATE POLICY "storage_attachments_insert" ON storage.objects FOR INSERT WITH CHECK (
  bucket_id = 'private-attachments'
  AND auth.role() = 'authenticated'
  AND public.has_workspace_role((string_to_array(name, '/'))[1]::uuid, ARRAY['owner', 'admin', 'editor', 'member'])
);

CREATE POLICY "storage_attachments_delete" ON storage.objects FOR DELETE USING (
  bucket_id = 'private-attachments'
  AND auth.role() = 'authenticated'
  AND public.has_workspace_role((string_to_array(name, '/'))[1]::uuid, ARRAY['owner', 'admin'])
);

-- ----------------------------------------------------------------------------
-- Prevent Dependency Cycles in task_dependencies
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.prevent_task_dependency_cycle()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_has_cycle BOOLEAN;
BEGIN
  WITH RECURSIVE dep_tree AS (
    SELECT NEW.depends_on_task_id AS node_id
    UNION
    SELECT td.depends_on_task_id
    FROM public.task_dependencies td
    INNER JOIN dep_tree dt ON td.task_id = dt.node_id
  )
  SELECT EXISTS (SELECT 1 FROM dep_tree WHERE node_id = NEW.task_id) INTO v_has_cycle;

  IF v_has_cycle THEN
    RAISE EXCEPTION 'Dependency cycle detected for task %', NEW.task_id;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_prevent_task_dep_cycle ON public.task_dependencies;
CREATE TRIGGER trg_prevent_task_dep_cycle
  BEFORE INSERT OR UPDATE ON public.task_dependencies
  FOR EACH ROW EXECUTE FUNCTION public.prevent_task_dependency_cycle();

-- ----------------------------------------------------------------------------
-- Idempotent Task Sync RPC with Optimistic Concurrency Control
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.sync_task_upsert(
  p_client_op_id TEXT,
  p_task_id UUID,
  p_workspace_id UUID,
  p_base_version BIGINT,
  p_payload JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_existing_op public.synchronization_operations%ROWTYPE;
  v_existing_task public.tasks%ROWTYPE;
  v_new_version BIGINT;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT public.has_workspace_role(p_workspace_id, ARRAY['owner', 'admin', 'editor', 'member']) THEN
    RAISE EXCEPTION 'Insufficient workspace permissions';
  END IF;

  -- Idempotency check
  SELECT * INTO v_existing_op FROM public.synchronization_operations WHERE client_op_id = p_client_op_id;
  IF FOUND THEN
    RETURN jsonb_build_object('status', v_existing_op.status, 'applied_version', v_existing_op.applied_version, 'idempotent_replay', TRUE);
  END IF;

  SELECT * INTO v_existing_task FROM public.tasks WHERE id = p_task_id;

  IF NOT FOUND THEN
    INSERT INTO public.tasks (
      id, workspace_id, project_id, category_id, creator_id, title, description,
      priority, status, kanban_column, sort_order, progress_pct,
      start_at, due_at, due_timezone, is_all_day, estimated_minutes, actual_minutes,
      visibility, is_favorite, is_archived, is_deleted, client_op_id
    ) VALUES (
      p_task_id,
      p_workspace_id,
      NULLIF(p_payload->>'project_id', '')::uuid,
      NULLIF(p_payload->>'category_id', '')::uuid,
      auth.uid(),
      COALESCE(p_payload->>'title', 'Untitled Task'),
      COALESCE(p_payload->>'description', ''),
      COALESCE(p_payload->>'priority', 'medium'),
      COALESCE(p_payload->>'status', 'pending'),
      COALESCE(p_payload->>'kanban_column', 'Pending'),
      COALESCE((p_payload->>'sort_order')::double precision, 0),
      COALESCE((p_payload->>'progress_pct')::integer, 0),
      NULLIF(p_payload->>'start_at', '')::timestamptz,
      NULLIF(p_payload->>'due_at', '')::timestamptz,
      COALESCE(p_payload->>'due_timezone', 'Asia/Kolkata'),
      COALESCE((p_payload->>'is_all_day')::boolean, FALSE),
      NULLIF(p_payload->>'estimated_minutes', '')::integer,
      COALESCE((p_payload->>'actual_minutes')::integer, 0),
      COALESCE(p_payload->>'visibility', 'workspace'),
      COALESCE((p_payload->>'is_favorite')::boolean, FALSE),
      COALESCE((p_payload->>'is_archived')::boolean, FALSE),
      COALESCE((p_payload->>'is_deleted')::boolean, FALSE),
      p_client_op_id
    )
    RETURNING version INTO v_new_version;

    INSERT INTO public.synchronization_operations (client_op_id, user_id, workspace_id, entity_type, entity_id, operation, base_version, applied_version, status)
    VALUES (p_client_op_id, auth.uid(), p_workspace_id, 'task', p_task_id, 'create', 0, v_new_version, 'applied');

    RETURN jsonb_build_object('status', 'applied', 'applied_version', v_new_version);
  END IF;

  -- Optimistic concurrency check
  IF p_base_version IS NOT NULL AND v_existing_task.version <> p_base_version THEN
    INSERT INTO public.synchronization_operations (
      client_op_id, user_id, workspace_id, entity_type, entity_id, operation, base_version, applied_version, status, conflict_payload
    ) VALUES (
      p_client_op_id, auth.uid(), p_workspace_id, 'task', p_task_id, 'update', p_base_version, v_existing_task.version, 'conflict', to_jsonb(v_existing_task)
    );
    RETURN jsonb_build_object(
      'status', 'conflict',
      'server_version', v_existing_task.version,
      'server_record', to_jsonb(v_existing_task)
    );
  END IF;

  UPDATE public.tasks SET
    title = COALESCE(p_payload->>'title', title),
    description = COALESCE(p_payload->>'description', description),
    priority = COALESCE(p_payload->>'priority', priority),
    status = COALESCE(p_payload->>'status', status),
    kanban_column = COALESCE(p_payload->>'kanban_column', kanban_column),
    progress_pct = COALESCE((p_payload->>'progress_pct')::integer, progress_pct),
    due_at = CASE WHEN p_payload ? 'due_at' THEN NULLIF(p_payload->>'due_at', '')::timestamptz ELSE due_at END,
    is_archived = COALESCE((p_payload->>'is_archived')::boolean, is_archived),
    is_deleted = COALESCE((p_payload->>'is_deleted')::boolean, is_deleted),
    completed_at = CASE WHEN (p_payload->>'status') = 'completed' AND completed_at IS NULL THEN NOW() ELSE completed_at END,
    client_op_id = p_client_op_id
  WHERE id = p_task_id
  RETURNING version INTO v_new_version;

  INSERT INTO public.synchronization_operations (client_op_id, user_id, workspace_id, entity_type, entity_id, operation, base_version, applied_version, status)
  VALUES (p_client_op_id, auth.uid(), p_workspace_id, 'task', p_task_id, 'update', p_base_version, v_new_version, 'applied');

  RETURN jsonb_build_object('status', 'applied', 'applied_version', v_new_version);
END;
$$;

-- ----------------------------------------------------------------------------
-- Accept Workspace Invitation RPC
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.accept_workspace_invitation(p_token_hash TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_inv public.workspace_invitations%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT * INTO v_inv
  FROM public.workspace_invitations
  WHERE token_hash = p_token_hash
    AND status = 'pending'
    AND expires_at > NOW()
    AND use_count < max_uses
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Invitation is invalid, expired, or already used';
  END IF;

  INSERT INTO public.workspace_members (workspace_id, user_id, role, invited_by)
  VALUES (v_inv.workspace_id, auth.uid(), v_inv.role, v_inv.invited_by)
  ON CONFLICT (workspace_id, user_id) DO UPDATE SET role = EXCLUDED.role;

  UPDATE public.workspace_invitations
  SET use_count = use_count + 1,
      status = CASE WHEN use_count + 1 >= max_uses THEN 'accepted' ELSE 'pending' END
  WHERE id = v_inv.id;

  RETURN jsonb_build_object('workspace_id', v_inv.workspace_id, 'role', v_inv.role);
END;
$$;
