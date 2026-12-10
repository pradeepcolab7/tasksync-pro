# Security Architecture

- **Database Isolation**: PostgreSQL Row-Level Security (RLS) on all 53 tables (`is_workspace_member`, `has_workspace_role`).
- **Local Isolation**: Drift local database rows are partitioned by `userId`.
- **Backup Encryption**: AES-256-GCM with unique 96-bit random IVs; keys never stored in `TaskSync-Pro-Data`.
- **Credential Hygiene**: Service role keys, OAuth secrets, GitHub App keys, and AI keys live exclusively in server-side Edge Function secrets.
- **Export Safety**: OWASP CSV/XLSX formula injection sanitization (`=`, `+`, `-`, `@`).
