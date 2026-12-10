@echo off
call "%~dp000_ENV_PATH.bat"
cd /d "%~dp0.."
echo [%date% %time%] Building Signed Release APK and App Bundle...
if not exist "android\key.properties" (
  echo ERROR: android\key.properties not found. See docs\ANDROID_SIGNING_GUIDE.md.
  exit /b 1
)
if not exist ".env" (
  echo ERROR: .env not found. Refusing to build an APK without Supabase configuration.
  exit /b 1
)
flutter build apk --release --dart-define-from-file=.env
if errorlevel 1 exit /b 1
flutter build apk --release --split-per-abi --dart-define-from-file=.env
if errorlevel 1 exit /b 1
flutter build appbundle --release --dart-define-from-file=.env
if errorlevel 1 exit /b 1
echo [%date% %time%] Release APK and AAB built successfully.
