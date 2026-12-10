# 08 — Database Integrity Report

## Local Persistence (Drift + SQLite WASM / Native)
- **Web Engine**: `drift_worker.js` + `sqlite3.wasm` (`lib/core/database/local_database.dart`).
- **Tables Verified**: `LocalWorkspaces`, `LocalProjects`, `LocalTasks`, `LocalSyncOutbox`, `LocalCalendarEvents`, `LocalNotes`, `LocalHabits`, `LocalGoals`, `LocalFocusSessions`, `LocalManuscripts`, and supporting academic/notification tables.
- **Data Isolation**: Verified by `test/database_and_sync_test.dart` (independent `userId` partitioning and demo data cleanup without affecting real tasks).
- **Reload Persistence**: Verified in Chromium across Tasks, Notes, Goals, Habits, Research Manuscripts, and Settings (`ThemeMode`).
- **Cloud Schema**: All 5 Supabase migrations (`0001`–`0005`, 53 tables + RLS + RPC/Storage) applied to `qcgrfraxjkjdjchjgnfk.supabase.co`.
