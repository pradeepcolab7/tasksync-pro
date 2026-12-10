-- ============================================================================
-- TaskSync Pro — Local Development Seed Data
-- ============================================================================
-- Note: In Supabase local dev, auth.users rows are created via Auth API / Studio.
-- This seed file provides a helper function to populate clearly labeled
-- demonstration records ONLY when explicitly requested by a user in Demo Mode.
-- ============================================================================

INSERT INTO public.app_releases (
  version_name,
  version_code,
  minimum_supported_code,
  is_required,
  release_notes,
  apk_size_bytes,
  apk_sha256,
  download_url,
  is_active
) VALUES (
  '1.0.0',
  1,
  1,
  FALSE,
  'Initial release of TaskSync Pro with offline-first sync, calendar, Kanban/Gantt, research manuscripts, academic planner, and encrypted GitHub backup support.',
  28500000,
  '0000000000000000000000000000000000000000000000000000000000000000',
  'https://github.com/OWNER/TaskSync-Pro-Source/releases/download/v1.0.0/TaskSync-Pro-release.apk',
  TRUE
)
ON CONFLICT (version_code) DO NOTHING;
