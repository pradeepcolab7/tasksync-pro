# Supabase Backend Setup

1. Create a Supabase project (free tier supports up to 500 MB database, 1 GB file storage, 50,000 MAUs; check current limits at supabase.com/pricing).
2. Link your project: `supabase link --project-ref <your-ref>`
3. Push migrations: `supabase db push` (applies `0001` through `0005` including all 53 tables, RLS policies, storage bucket `private-attachments`, and RPCs).
4. Set Edge Function secrets:
   - `GOOGLE_OAUTH_CLIENT_ID`, `GOOGLE_OAUTH_CLIENT_SECRET`
   - `BACKUP_MASTER_KEY_B64`, `BACKUP_KEY_VERSION`, `GITHUB_BACKUP_REPO_OWNER`, `GITHUB_BACKUP_REPO_NAME`, `GITHUB_APP_INSTALLATION_TOKEN`
   - `OPENAI_API_KEY`, `GEMINI_API_KEY` (optional)
5. Deploy Edge Functions via `scripts\11_DEPLOY_BACKEND.bat`.
