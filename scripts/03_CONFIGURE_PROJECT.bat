@echo off
call "%~dp000_ENV_PATH.bat"
cd /d "%~dp0.."
echo [%date% %time%] Validating project configuration...
if not exist ".env" (
  echo NOTICE: .env not found. Copying .env.example to .env for local configuration.
  copy ".env.example" ".env" >nul
)
flutter analyze --no-fatal-infos
if errorlevel 1 exit /b 1
echo [%date% %time%] Configuration valid.
