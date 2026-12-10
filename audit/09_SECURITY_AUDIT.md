# 09 — Security Audit

- **Secrets Management**: `.env` is excluded via `.gitignore`; only public `SUPABASE_URL` and `SUPABASE_ANON_KEY` (`sb_publishable_*`) are compiled into the web bundle via `--dart-define-from-file=.env`. Server-side secrets remain excluded from client builds.
- **Spreadsheet Formula Injection**: `ExportService` neutralizes leading `=`, `+`, `-`, `@` in CSV/XLSX exports (verified in `test/ai_and_export_test.dart`).
- **Local PIN Security**: `SecurityService` hashes PINs with a random 16-byte salt and 10,000-round SHA-256 key stretching (`flutter_secure_storage`).
- **Database Isolation & RLS**: Local queries filter by `userId` (`test/database_and_sync_test.dart`); Supabase migrations `0001`–`0005` enforce Row Level Security on cloud tables.
