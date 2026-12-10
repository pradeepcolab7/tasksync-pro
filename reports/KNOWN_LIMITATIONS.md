# TaskSync Pro — Known Limitations & External Prerequisites

1. **Supabase Cloud Project**: Live multi-user cloud synchronization, RLS enforcement on remote PostgreSQL, Google Calendar OAuth token exchange, and Edge Functions require creating a Supabase project, running `supabase db push`, and providing `SUPABASE_URL` and `SUPABASE_ANON_KEY` in `.env` (or `--dart-define`). Without them, the app operates in local offline-first mode.
2. **Docker Desktop**: Local Supabase database testing (`supabase start` / `supabase db reset` / `rls_isolation_test.sql`) requires Docker Desktop, which requires administrator privileges to install on Windows 11 and was not installed automatically.
3. **Private GitHub Backup (`TaskSync-Pro-Data`)**: Automated server-side backups require configuring a GitHub App installation token (`GITHUB_APP_INSTALLATION_TOKEN`), `GITHUB_BACKUP_REPO_OWNER`, `GITHUB_BACKUP_REPO_NAME`, and `BACKUP_MASTER_KEY_B64` in Supabase Edge Function Secrets / GitHub Actions Secrets.
4. **Release Signing Keystore**: Production Play Store/distribution release builds require generating your private `tasksync-release.jks` keystore and `android/key.properties` (never committed to source control).
5. **Android Device / Emulator**: Physical device installation (`adb install`) and OEM battery-optimization / biometric hardware tests require a connected Android smartphone or emulator.
6. **Firebase Push Notifications (FCM)**: Remote push notifications require adding your Firebase project's `google-services.json` to `android/app/`.
7. **GitHub Git History Retention**: Deleting a snapshot file from the current branch of `TaskSync-Pro-Data` does not automatically erase historical Git objects; cryptographic erasure via key rotation is required for permanent invalidation.
8. **Web Browser Storage**: Flutter Web offline persistence relies on browser IndexedDB/WASM storage, which is subject to browser quota and user site-data clearing.
