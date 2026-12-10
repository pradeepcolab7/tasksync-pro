# TaskSync Pro — Test Report

**Execution Date:** 2026-12-04  
**Flutter / Dart:** Flutter 3.50.1 (stable) / Dart 3.14.0

## Summary
- **Static Analysis (`flutter analyze --no-fatal-infos`)**: PASS (0 errors, 0 warnings; 43 info deprecation notices)
- **Automated Flutter Tests (`flutter test`)**: **9 executed, 9 passed, 0 failed**
  - `test/ai_and_export_test.dart`: 5/5 PASS (AI deterministic NL parser, CSV/XLSX formula-injection sanitization, iCalendar `.ics` export, SyncService exponential backoff)
  - `test/database_and_sync_test.dart`: 3/3 PASS (Drift SQLite multi-user isolation, demo data seed/remove, durable sync outbox enqueueing)
  - `test/widget_test.dart`: 1/1 PASS (TaskSyncProApp renders Smart Dashboard and 5 navigation tabs)
- **Encrypted Backup & Restore CLI (`scripts/backup_restore_cli.py`)**: PASS
  - AES-256-GCM encryption + SHA-256 verification (`--verify`): PASS
  - Dry-run restoration & record count reconciliation (`--restore --dry-run`): PASS
- **Security Secret Scan (`scripts/14_VERIFY_SECURITY.bat`)**: PASS (no hardcoded API keys or tokens in `lib/`)

## Not Run / Blocked (External Prerequisites)
- **Live PostgreSQL RLS Isolation Test (`supabase/tests/rls_isolation_test.sql`)**: NOT RUN (Docker Desktop not installed; requires admin privileges)
- **Physical Android Device / Emulator Install (`adb install`)**: NOT RUN (no physical device or emulator connected)
- **Google Calendar Live OAuth Sync**: BLOCKED (requires user Google Cloud OAuth Client ID/Secret)
- **Live GitHub Backup Push (`TaskSync-Pro-Data`)**: NOT RUN (requires user GitHub App installation token & `BACKUP_MASTER_KEY_B64` in Supabase secrets)
