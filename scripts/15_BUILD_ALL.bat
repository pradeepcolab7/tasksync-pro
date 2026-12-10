@echo off
call "%~dp002_INSTALL_DEPENDENCIES.bat"
if errorlevel 1 exit /b 1
call "%~dp007_RUN_ALL_TESTS.bat"
if errorlevel 1 exit /b 1
call "%~dp008_BUILD_DEBUG_APK.bat"
if errorlevel 1 exit /b 1
call "%~dp010_BUILD_WEB_RELEASE.bat"
if errorlevel 1 exit /b 1
call "%~dp014_VERIFY_SECURITY.bat"
if errorlevel 1 exit /b 1
echo [%date% %time%] Complete build pipeline finished successfully.
