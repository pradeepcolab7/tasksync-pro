# 13 — Changelog (v2 Production Optimization)

- **Supabase & Deploy**: Configured `.env`, deployed all 5 SQL migrations (`0001`–`0005`, 53 tables) to `qcgrfraxjkjdjchjgnfk.supabase.co`, and published to `https://pradeepcolab7.github.io/tasksync-pro/`.
- **UI/UX Redesign**: Implemented Midnight Navy Bento Grid Dashboard (`dashboard_screen.dart`), collapsible sidebar + top header bar (`app_shell.dart`), and centralized `AppTokens` design system (`app_theme.dart`).
- **Functional Fixes**:
  - Added Delete buttons + empty-title validation to Goals, Habits, and Research Manuscripts.
  - Added Edit Task, inline Subtasks, Project assignment, Estimated minutes, Sort, and Priority filters.
  - Added Edit/Delete Project with live completion % and Edit/Pin Note.
  - Fixed Smart Parse `"highest"`/`"high"`/`"low"` keyword matching.
  - Added persistent Settings (`SettingsPersistence`) and updated PWA `index.html` / `manifest.json`.
