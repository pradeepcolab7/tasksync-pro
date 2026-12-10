@echo off
call "%~dp000_ENV_PATH.bat"
cd /d "%~dp0.."
echo [%date% %time%] Building Production Web Application...
if exist ".env" (
  flutter build web --release --dart-define-from-file=.env --base-href=/tasksync-pro/
) else (
  flutter build web --release --base-href=/tasksync-pro/
)
if errorlevel 1 exit /b 1
echo [%date% %time%] Web release built at build\web
