import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const authHeader = req.headers.get('Authorization') ?? '';

    const userClient = createClient(supabaseUrl, Deno.env.get('SUPABASE_ANON_KEY')!, {
      global: { headers: { Authorization: authHeader } },
    });
    const adminClient = createClient(supabaseUrl, serviceKey);

    const { data: { user }, error: userErr } = await userClient.auth.getUser();
    if (userErr || !user) {
      return new Response(JSON.stringify({ error: 'Unauthorized' }), { status: 401, headers: corsHeaders });
    }

    const { data: roleRow } = await adminClient
      .from('user_roles')
      .select('role, is_suspended')
      .eq('user_id', user.id)
      .single();

    if (!roleRow || roleRow.is_suspended || !['super_admin', 'admin'].includes(roleRow.role)) {
      return new Response(JSON.stringify({ error: 'Forbidden' }), { status: 403, headers: corsHeaders });
    }

    const body = await req.json();
    const action = body.action as string;

    if (action === 'list_users') {
      const { data: usersData, error } = await adminClient.auth.admin.listUsers({ perPage: 100 });
      if (error) throw error;
      const { data: roles } = await adminClient.from('user_roles').select('*');
      const roleMap = new Map((roles ?? []).map((r: any) => [r.user_id, r]));
      const items = usersData.users.map((u) => {
        const r = roleMap.get(u.id);
        return {
          id: u.id,
          email: u.email,
          full_name: u.user_metadata?.full_name ?? '',
          email_confirmed_at: u.email_confirmed_at,
          created_at: u.created_at,
          last_sign_in_at: u.last_sign_in_at,
          role: r?.role ?? 'registered_user',
          is_suspended: r?.is_suspended ?? false,
        };
      });
      return new Response(JSON.stringify({ users: items }), { headers: { ...corsHeaders, 'Content-Type': 'application/json' } });
    }

    const targetUserId = body.target_user_id as string | undefined;
    if (!targetUserId) {
      return new Response(JSON.stringify({ error: 'target_user_id required' }), { status: 400, headers: corsHeaders });
    }

    if (action === 'suspend_user' || action === 'reactivate_user') {
      const suspend = action === 'suspend_user';
      if (suspend && targetUserId === user.id) {
        return new Response(JSON.stringify({ error: 'Cannot suspend your own account' }), { status: 400, headers: corsHeaders });
      }
      await adminClient.from('user_roles').update({
        is_suspended: suspend,
        suspended_at: suspend ? new Date().toISOString() : null,
      }).eq('user_id', targetUserId);
      await adminClient.from('admin_audit_logs').insert({
        actor_id: user.id,
        action,
        target_user_id: targetUserId,
      });
      return new Response(JSON.stringify({ ok: true }), { headers: { ...corsHeaders, 'Content-Type': 'application/json' } });
    }

    if (action === 'change_role') {
      if (roleRow.role !== 'super_admin') {
        return new Response(JSON.stringify({ error: 'Super Administrator role required' }), { status: 403, headers: corsHeaders });
      }
      const newRole = body.role as string;
      if (!['super_admin', 'admin', 'registered_user'].includes(newRole)) {
        return new Response(JSON.stringify({ error: 'Invalid role' }), { status: 400, headers: corsHeaders });
      }
      if (newRole !== 'super_admin') {
        const { count } = await adminClient
          .from('user_roles')
          .select('*', { count: 'exact', head: true })
          .eq('role', 'super_admin')
          .eq('is_suspended', false);
        if ((count ?? 0) <= 1 && targetUserId === user.id) {
          return new Response(JSON.stringify({ error: 'Last Super Administrator cannot be demoted' }), { status: 400, headers: corsHeaders });
        }
      }
      await adminClient.from('user_roles').update({ role: newRole }).eq('user_id', targetUserId);
      await adminClient.from('admin_audit_logs').insert({
        actor_id: user.id,
        action: 'change_role',
        target_user_id: targetUserId,
        metadata: { new_role: newRole },
      });
      return new Response(JSON.stringify({ ok: true }), { headers: { ...corsHeaders, 'Content-Type': 'application/json' } });
    }

    return new Response(JSON.stringify({ error: 'Unknown action' }), { status: 400, headers: corsHeaders });
  } catch (err: any) {
    return new Response(JSON.stringify({ error: err.message ?? String(err) }), { status: 500, headers: corsHeaders });
  }
});
