@echo off
call "%~dp000_ENV_PATH.bat"
cd /d "%~dp0.."
echo [%date% %time%] Running Dart format check...
dart format --output=none --set-exit-if-changed lib test
echo [%date% %time%] Running Flutter static analysis...
flutter analyze --no-fatal-infos
if errorlevel 1 exit /b 1
echo [%date% %time%] Running Flutter unit & widget tests...
flutter test
if errorlevel 1 exit /b 1
echo [%date% %time%] All tests passed.
