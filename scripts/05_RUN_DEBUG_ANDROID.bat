@echo off
call "%~dp000_ENV_PATH.bat"
cd /d "%~dp0.."
echo [%date% %time%] Launching TaskSync Pro on Android (debug)...
if exist ".env" (
  flutter run --dart-define-from-file=.env
) else (
  flutter run
)
