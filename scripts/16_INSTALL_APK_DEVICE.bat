@echo off
call "%~dp000_ENV_PATH.bat"
cd /d "%~dp0.."
echo [%date% %time%] Installing Debug APK via ADB...
adb devices
adb install -r build\app\outputs\flutter-apk\app-debug.apk
