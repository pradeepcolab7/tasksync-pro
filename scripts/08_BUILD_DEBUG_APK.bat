@echo off
call "%~dp000_ENV_PATH.bat"
cd /d "%~dp0.."
echo [%date% %time%] Building Debug APK...
flutter build apk --debug
if errorlevel 1 exit /b 1
echo [%date% %time%] Debug APK built at build\app\outputs\flutter-apk\app-debug.apk
