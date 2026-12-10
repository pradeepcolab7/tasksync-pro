@echo off
call "%~dp000_ENV_PATH.bat"
cd /d "%~dp0.."
echo [%date% %time%] Building Debug APK...
if exist ".env" (
  flutter build apk --debug --dart-define-from-file=.env
) else (
  echo WARNING: .env not found. APK will run in local offline-first mode.
  flutter build apk --debug
)
if errorlevel 1 exit /b 1
echo [%date% %time%] Debug APK built at build\app\outputs\flutter-apk\app-debug.apk
