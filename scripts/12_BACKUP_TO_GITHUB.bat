@echo off
cd /d "%~dp0.."
echo [%date% %time%] Running AES-256-GCM Encrypted Backup CLI...
if "%BACKUP_MASTER_KEY_B64%"=="" (
  echo ERROR: Set BACKUP_MASTER_KEY_B64 environment variable before running.
  exit /b 1
)
python scripts\backup_restore_cli.py --help
echo To trigger remote GitHub backup via Supabase Edge Function, invoke github-encrypted-backup with service role authorization.
