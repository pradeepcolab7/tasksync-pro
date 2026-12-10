@echo off
call "%~dp000_ENV_PATH.bat"
cd /d "%~dp0.."
echo [%date% %time%] Launching TaskSync Pro Web App in Chrome...
if exist ".env" (
  flutter run -d chrome --dart-define-from-file=.env
) else (
  flutter run -d chrome
)
