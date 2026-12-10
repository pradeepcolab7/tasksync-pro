# 09 — Admin Security & RBAC Report (V3.0)

- **Database Schema (`0006_v3_rbac_admin_and_rls.sql`)**: Applied to Supabase (`qcgrfraxjkjdjchjgnfk`).
  - `public.user_roles`: `super_admin`, `admin`, `registered_user`, `is_suspended` flag. RLS allows `SELECT` own row only; no client `INSERT`/`UPDATE`/`DELETE`.
  - `public.admin_audit_logs`: Immutable audit trail readable only by `has_admin_role(auth.uid())`.
  - `on_auth_user_created`: Trigger auto-provisions `profiles`, `user_roles` (`registered_user`), and default personal `workspaces`.
  - `get_admin_platform_stats()`: `SECURITY DEFINER` RPC returning aggregate counts without exposing private task descriptions or notes.
- **Admin UI (`/#/admin`)**: Protected by `userRoleProvider` guard (verified in `test/v3_auth_rbac_and_migration_test.dart`).
- **Edge Function**: `supabase/functions/admin-operations/index.ts` implements `list_users`, `suspend_user`, `reactivate_user`, and `change_role` (with last-super-admin protection).
- **External Action Required**:
  1. Deploy `admin-operations` via `supabase login` + `supabase functions deploy admin-operations`.
  2. Provision `pradeepcolab7@gmail.com` via registration/OTP, promote to `super_admin` in `public.user_roles` via SQL Editor, and enroll TOTP MFA in `/#/auth`.
