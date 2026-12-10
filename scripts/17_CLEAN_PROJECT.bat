@echo off
call "%~dp000_ENV_PATH.bat"
cd /d "%~dp0.."
echo [%date% %time%] Cleaning generated build artifacts...
flutter clean
echo [%date% %time%] Clean complete.
