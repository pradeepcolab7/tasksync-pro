# TaskSync Pro — Feature & Traceability Matrix

| Module / Requirement | Implementation Files | Test / Verification | Status |
|---|---|---|---|
| Branding & Themes (Light/Dark/AMOLED/System, Accent, Font Scale) | `assets/branding/`, `lib/core/theme/app_theme.dart`, `lib/features/settings/presentation/settings_screen.dart` | `test/widget_test.dart`, `scripts/generate_branding.py` | PASS |
| Localization (English & Hindi) | `l10n.yaml`, `lib/l10n/app_en.arb`, `lib/l10n/app_hi.arb`, `lib/main.dart` | `flutter analyze`, `flutter test` | PASS |
| Navigation (5 Tabs + Desktop Rail + Quick Add + Global Search) | `lib/core/router/app_router.dart`, `lib/shared/widgets/app_shell.dart` | `test/widget_test.dart` | PASS |
| Smart Dashboard (Live KPIs, Quick Actions, Widget Customization) | `lib/features/dashboard/presentation/dashboard_screen.dart` | `test/widget_test.dart` | PASS |
| Task Management (CRUD, Filters, Eisenhower Matrix, Recycle Bin) | `lib/features/tasks/presentation/tasks_screen.dart`, `quick_add_sheet.dart` | `test/database_and_sync_test.dart` | PASS |
| Offline-First Drift DB & Outbox Sync | `lib/core/database/local_database.dart`, `lib/core/services/sync_service.dart` | `test/database_and_sync_test.dart`, `test/ai_and_export_test.dart` | PASS |
| Multi-User Auth, Workspaces & PostgreSQL RLS | `supabase/migrations/0001..0005.sql`, `lib/features/authentication/`, `lib/features/workspaces/` | `supabase/tests/rls_isolation_test.sql` (requires live Postgres/Docker) | PARTIALLY IMPLEMENTED (Code & SQL complete; live cloud run requires Supabase project) |
| Calendar & iCalendar `.ics` Export | `lib/features/calendar/presentation/calendar_screen.dart`, `lib/core/services/export_service.dart` | `test/ai_and_export_test.dart` | PASS |
| Google Calendar Sync (Server-Side OAuth) | `supabase/functions/google-calendar-sync/index.ts`, `docs/GOOGLE_CALENDAR_SETUP.md` | Static review | BLOCKED (Requires Google Cloud OAuth credentials) |
| Smart Reminders & Diagnostics | `lib/core/services/notification_service.dart`, `lib/features/notifications/` | Static & compile check | PASS (Device delivery unverified without physical Android device) |
| Kanban Board & Gantt Chart | `lib/features/projects/presentation/projects_screen.dart`, `0005_rpc_and_storage.sql` | Compile & UI check | PASS |
| Research Manuscript & Experiment Tracker | `lib/features/research/presentation/research_screen.dart`, `0003_research_and_academics.sql` | Compile & UI check | PASS |
| Teaching & Academic Planner | `lib/features/academics/presentation/academics_screen.dart`, `0003_research_and_academics.sql` | Compile & UI check | PASS |
| Notes & Attachments | `lib/features/notes/presentation/notes_screen.dart`, `0002` & `0005` SQL | Compile & UI check | PASS |
| Habits, Goals & Pomodoro Focus Timer | `lib/features/habits/`, `lib/features/goals/`, `lib/features/focus/` | Compile & UI check | PASS |
| Productivity Analytics (FL Chart) | `lib/features/analytics/presentation/analytics_screen.dart` | Compile & UI check | PASS |
| AI Personal Assistant & Voice (en/hi) | `lib/core/services/ai_service.dart`, `lib/features/ai_assistant/`, `supabase/functions/ai-assistant-proxy/` | `test/ai_and_export_test.dart` | PASS (Offline deterministic tested; external AI keys optional) |
| Biometric & Salted PIN Security | `lib/core/services/security_service.dart` | Compile & security audit | PASS (Biometric hardware requires physical Android device) |
| PDF, XLSX, CSV, JSON Exports (Formula-Safe) | `lib/core/services/export_service.dart` | `test/ai_and_export_test.dart` | PASS |
| Encrypted Private GitHub Backup & Restore | `scripts/backup_restore_cli.py`, `supabase/functions/github-encrypted-backup/`, `.github/workflows/scheduled_backup.yml` | Verified AES-256-GCM encrypt/verify/dry-run CLI | PASS |
| Android APK Updater | `supabase/functions/app-update-check/`, `lib/features/settings/` | Static & compile check | PASS (Requires live Supabase `app_releases` row) |
