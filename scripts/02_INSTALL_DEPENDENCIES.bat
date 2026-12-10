@echo off
call "%~dp000_ENV_PATH.bat"
cd /d "%~dp0.."
echo [%date% %time%] Installing Flutter & Dart dependencies...
flutter pub get
if errorlevel 1 exit /b 1
echo [%date% %time%] Running Drift code generation (build_runner)...
dart run build_runner build --delete-conflicting-outputs
if errorlevel 1 exit /b 1
echo [%date% %time%] Dependencies installed and generated successfully.
