# Firebase Push Notifications Setup

1. Create a Firebase project and register Android (`com.tasksyncpro.app`) and Web apps.
2. Place `google-services.json` in `android/app/` (gitignored; never commit live credentials).
3. Local reminders use `flutter_local_notifications` with `Asia/Kolkata` timezone by default.
4. Android OEM battery optimization (Doze mode) may defer background alarms; use the in-app **Notifications -> Diagnostic Screen** to verify permissions and send a test reminder.
