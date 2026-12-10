# TaskSync Pro — Installation Guide

## Prerequisites (Windows 11)
- Flutter SDK (3.50.x+) & Dart SDK
- JDK 17 (Temurin / OpenJDK 17)
- Android SDK (API 35, Build-Tools 35.0.0, Platform-Tools)
- Git, Python 3.12+ (for backup CLI), Supabase CLI

## Quick Start
1. Run `scripts\01_CHECK_ENVIRONMENT.bat` to verify all SDKs.
2. Copy `.env.example` to `.env` and fill in your `SUPABASE_URL` and `SUPABASE_ANON_KEY` (leave blank to run in offline-first local mode).
3. Run `scripts\02_INSTALL_DEPENDENCIES.bat` to fetch pub packages and generate Drift database code.
4. Run `scripts\06_RUN_WEB_APP.bat` for Flutter Web or `scripts\08_BUILD_DEBUG_APK.bat` for Android APK.
