@echo off
call "%~dp000_ENV_PATH.bat"
echo [%date% %time%] Checking TaskSync Pro development environment...
flutter doctor -v
if errorlevel 1 exit /b 1
java -version
if errorlevel 1 exit /b 1
supabase --version
git --version
echo [%date% %time%] Environment check complete.
