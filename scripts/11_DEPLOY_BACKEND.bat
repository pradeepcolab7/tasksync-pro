@echo off
call "%~dp000_ENV_PATH.bat"
cd /d "%~dp0.."
echo [%date% %time%] Deploying Supabase migrations and Edge Functions...
set /p CONFIRM="Deploy to linked Supabase project? (yes/no): "
if /i not "%CONFIRM%"=="yes" exit /b 1
supabase db push
if errorlevel 1 exit /b 1
supabase functions deploy google-calendar-sync
supabase functions deploy ai-assistant-proxy
supabase functions deploy github-encrypted-backup
supabase functions deploy app-update-check
echo [%date% %time%] Backend deployment complete.
