@echo off
if exist "D:\dev-tools\flutter\bin" set "PATH=D:\dev-tools\flutter\bin;%PATH%"
if exist "D:\dev-tools\jdk-17\bin" (
  set "JAVA_HOME=D:\dev-tools\jdk-17"
  set "PATH=D:\dev-tools\jdk-17\bin;%PATH%"
)
if exist "D:\dev-tools\android-sdk" (
  set "ANDROID_HOME=D:\dev-tools\android-sdk"
  set "PATH=D:\dev-tools\android-sdk\cmdline-tools\latest\bin;D:\dev-tools\android-sdk\platform-tools;%PATH%"
)
if exist "D:\dev-tools\supabase" set "PATH=D:\dev-tools\supabase;%PATH%"
