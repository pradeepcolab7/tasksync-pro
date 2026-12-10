# Google Calendar Integration Setup

1. Open Google Cloud Console and enable **Google Calendar API**.
2. Configure OAuth Consent Screen (External/Internal) with minimal scope: `https://www.googleapis.com/auth/calendar.events`.
3. Add authorized redirect URIs for your Supabase Edge Function callback.
4. Store `GOOGLE_OAUTH_CLIENT_ID` and `GOOGLE_OAUTH_CLIENT_SECRET` in Supabase Edge Function Secrets — NEVER inside the Flutter APK or Web bundle.
5. Note: External OAuth apps requesting sensitive Calendar scopes require Google verification for >100 unverified test users.
