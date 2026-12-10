# 02 — Module-Wise Functional Audit

| Module | Route | Operations Verified | Status | Notes |
| :--- | :--- | :--- | :--- | :--- |
| Dashboard | `/#/dashboard` | KPI counts, Today Task stack, Active Projects, Recent Tasks (`All time`/`Monthly`/`Weekly`), Quick Add, Demo Data, Widget Customize | PASS | All metrics computed from live Drift streams |
| Tasks | `/#/tasks` | Create, Edit, Complete/Reopen, Duplicate, Move to Recycle Bin, Restore, Subtasks, Project link, Sort, Priority filter, Eisenhower Matrix, Export (PDF/CSV/XLSX/JSON) | PASS | Empty-title validation added |
| Calendar | `/#/calendar` | Calendar (Month/2-week/Week), Agenda, Timeline, Event creation, `.ics` export | PASS | Uses `table_calendar` + `Asia/Kolkata` |
| Projects | `/#/projects` | Create/Edit/Delete Project, live completion %, Kanban Board drag-and-drop, Gantt Chart | PASS | Live % computed from linked tasks |
| Shared Workspaces | `/#/workspaces` | Create Workspace, RBAC role chips (`OWNER`–`VIEWER`) | PASS | Local Drift persistence verified |
| Research Tracker | `/#/research` | Add Manuscript, Status dropdown, Delete Manuscript, title validation | PASS | Verified on live & v2 builds |
| Academic Planner | `/#/academics` | Add Subject, Teaching & Semester planner | PASS | Verified UI & persistence |
| Notes & Documents | `/#/notes` | Create, Edit, Pin/Unpin, Delete Note, title validation | PASS | Verified persistence across reload |
| Habit Tracker | `/#/habits` | New Habit, Daily check-in/streak, Pause/Resume, Delete Habit, title validation | PASS | Verified on live & v2 builds |
| Goal Management | `/#/goals` | New Goal, Increment Progress, Delete Goal, title validation | PASS | Verified across reload |
| Focus Timer | `/#/focus` | Focus (`25m`), Short (`5m`), Long (`15m`), Start/Pause/Reset/Complete | PASS | Uses `DateTime.now()` difference |
| Analytics | `/#/analytics` | Task status PieChart, Priority BarChart, Estimated vs Actual duration | PASS | Strictly derived from `localTasks` |
| AI Assistant & Voice | `/#/ai` | Deterministic NL parser (`critical`/`highest`/`urgent`/`high`/`low`), voice language `en-IN` | PASS | Unit tested |
| Notifications | `/#/notifications` | Briefing toggles, diagnostics (`Asia/Kolkata`), test reminder | PASS | Browser notifications permission-gated |
| Backup & Restore | `/#/backup` | AES-256-GCM GitHub backup UI | PARTIAL/BLOCKED | Requires Supabase Edge Function secrets & auth |
| Settings | `/#/settings` | Theme (`Light`/`Dark`/`AMOLED`/`System`), Accent, Font Scale, Language, PIN, Demo Data | PASS | Persisted across reload via `SettingsPersistence` |
| Profile & Account | `/#/auth` | `Backend: Connected`, Email/Register/Google/GitHub controls, JSON export | PASS | OAuth providers require Supabase dashboard config |
