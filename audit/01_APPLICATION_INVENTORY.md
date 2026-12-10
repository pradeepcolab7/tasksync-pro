# 01 — TaskSync Pro Application Inventory

## Stack & Architecture
- **Frontend**: Flutter Web (CanvasKit) + Material 3 (`lib/core/theme/app_theme.dart`)
- **State Management**: Riverpod (`flutter_riverpod` — `lib/app/providers.dart`)
- **Routing**: `go_router` hash-based routes (`lib/core/router/app_router.dart`)
- **Local Database**: Drift + SQLite WASM (`drift_worker.js`, `sqlite3.wasm`, `lib/core/database/local_database.dart`)
- **Cloud Backend**: Supabase (`qcgrfraxjkjdjchjgnfk.supabase.co`, 53 tables across migrations `0001`–`0005`)
- **Deploy Target**: GitHub Pages (`https://pradeepcolab7.github.io/tasksync-pro/`)

## Module & Route Inventory

| Module | Route | Source File | Key Features | Status |
| :--- | :--- | :--- | :--- | :--- |
| App Shell | ShellRoute | `lib/shared/widgets/app_shell.dart` | Collapsible sidebar, pending badge, top search bar, AI mic, sync chip, lang toggle, profile | Verified |
| Smart Dashboard | `/dashboard` | `lib/features/dashboard/presentation/dashboard_screen.dart` | Bento grid: Hero Create Task, AI/Focus promo, Task Overview KPIs, Today Task stack, Active Projects, Recent Tasks table (`All time`/`Monthly`/`Weekly`), Key Details | Verified |
| Tasks | `/tasks` | `lib/features/tasks/presentation/tasks_screen.dart` | Filters, priority filter, sort (`due`/`priority`/`title`/`newest`), Eisenhower Matrix, Recycle Bin, PDF/CSV/XLSX/JSON export, Edit/Duplicate/Delete | Verified |
| Task Editor | Modal | `lib/features/tasks/presentation/quick_add_sheet.dart` | Create & Edit, Smart Parse, Project link, Est. minutes, inline Subtasks, Date/Time picker, validation | Verified |
| Calendar | `/calendar` | `lib/features/calendar/presentation/calendar_screen.dart` | Month/2-week/Week Calendar, Agenda, Timeline, Event creation, `.ics` export | Verified |
| Projects | `/projects` | `lib/features/projects/presentation/projects_screen.dart` | Projects CRUD (create/edit/delete, live % from linked tasks), Kanban Board, Gantt Chart | Verified |
| Shared Workspaces | `/workspaces` | `lib/features/workspaces/presentation/workspaces_screen.dart` | Workspace creation, RBAC roles (`OWNER`–`VIEWER`) | Verified |
| Research Tracker | `/research` | `lib/features/research/presentation/research_screen.dart` | Manuscript pipeline, status transitions, Delete Manuscript, title validation | Verified |
| Academic Planner | `/academics` | `lib/features/academics/presentation/academics_screen.dart` | Subject & lecture schedule management | Verified |
| Notes & Documents | `/notes` | `lib/features/notes/presentation/notes_screen.dart` | Create/Edit/Pin/Delete notes, Markdown/checklist/meeting formats, title validation | Verified |
| Habit Tracker | `/habits` | `lib/features/habits/presentation/habits_screen.dart` | Daily/weekly/monthly habits, streaks, Pause/Resume, Delete Habit, title validation | Verified |
| Goal Management | `/goals` | `lib/features/goals/presentation/goals_screen.dart` | Horizons, progress increment, Delete Goal, title validation | Verified |
| Focus Timer | `/focus` | `lib/features/focus/presentation/focus_timer_screen.dart` | Timestamp-based Pomodoro (`25m`/`5m`/`15m`), session persistence | Verified |
| Analytics | `/analytics` | `lib/features/analytics/presentation/analytics_screen.dart` | Status pie chart, priority bar chart, estimated vs. actual duration | Verified |
| AI Assistant & Voice | `/ai` | `lib/features/ai_assistant/presentation/ai_assistant_screen.dart` | Deterministic NL parser, voice language (`en-IN`) | Verified |
| Notifications | `/notifications` | `lib/features/notifications/presentation/notifications_screen.dart` | Briefing toggles, diagnostics (`Asia/Kolkata`), test reminder | Verified |
| Backup & Restore | `/backup` | `lib/features/backup/presentation/backup_screen.dart` | AES-256-GCM encrypted GitHub backup UI | Verified |
| Settings | `/settings` | `lib/features/settings/presentation/settings_screen.dart` | Persisted Theme (`Light`/`Dark`/`AMOLED`/`System`), Accent, Font Scale, Language, PIN, Demo Data | Verified |
| Profile & Account | `/auth` | `lib/features/authentication/presentation/auth_screen.dart` | Supabase Auth (Email/Register/Google/GitHub), JSON export | Verified |
