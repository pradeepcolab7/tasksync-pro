# Database Schema Reference

TaskSync Pro uses 53 PostgreSQL tables in `supabase/migrations/0001`–`0005`:
- **Identity & Workspaces**: `profiles`, `user_settings`, `devices`, `workspaces`, `workspace_members`, `workspace_invitations`
- **Tasks & Projects**: `categories`, `projects`, `project_members`, `tasks`, `task_assignments`, `subtasks`, `task_dependencies`, `task_checklists`, `task_comments`, `tags`, `task_tags`, `reminders`, `recurrence_rules`
- **Calendar & Notes**: `calendars`, `calendar_events`, `event_attendees`, `calendar_integrations`, `notes`, `note_versions`, `attachments`
- **Research & Academics**: `manuscripts`, `manuscript_authors`, `manuscript_versions`, `reviewer_comments`, `research_experiments`, `research_datasets`, `publications`, `research_grants`, `conferences`, `academic_sessions`, `subjects`, `teaching_plans`, `lecture_schedules`, `student_projects`
- **Productivity & Ops**: `habits`, `habit_logs`, `goals`, `goal_milestones`, `focus_sessions`, `notifications`, `notification_preferences`, `activity_logs`, `synchronization_operations`, `backup_metadata`, `backup_jobs`, `app_releases`, `ai_usage_logs`

All tables enforce Row-Level Security (`ALTER TABLE ... ENABLE ROW LEVEL SECURITY`).
