# Windows 11 Setup Guide

All user-space development tools can be placed under `D:\dev-tools\` without requiring administrator privileges:
- `D:\dev-tools\flutter\bin`
- `D:\dev-tools\jdk-17\bin`
- `D:\dev-tools\android-sdk` (`platform-tools`, `platforms;android-35`, `build-tools;35.0.0`)
- `D:\dev-tools\supabase`

Every `.bat` script in `scripts/` automatically loads `scripts\00_ENV_PATH.bat` so you do not need to modify global system environment variables.
