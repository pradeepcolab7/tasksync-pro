@echo off
cd /d "%~dp0.."
echo [%date% %time%] Validating and Dry-Run Restoring Encrypted Backup...
if "%~1"=="" (
  echo Usage: 13_RESTORE_BACKUP.bat ^<path-to-snapshot.enc.json^>
  exit /b 1
)
python scripts\backup_restore_cli.py --restore "%~1" --dry-run
if errorlevel 1 exit /b 1
echo [%date% %time%] Dry-run restore verification succeeded.
