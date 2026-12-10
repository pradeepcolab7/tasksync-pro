@echo off
call "%~dp000_ENV_PATH.bat"
cd /d "%~dp0.."
echo [%date% %time%] Starting local Supabase stack (requires Docker Desktop)...
supabase start
if errorlevel 1 (
  echo ERROR: supabase start failed. Ensure Docker Desktop is running.
  exit /b 1
)
supabase db reset
if errorlevel 1 exit /b 1
echo [%date% %time%] Local database migrated and seeded.
