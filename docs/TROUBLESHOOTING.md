# Troubleshooting

- **Flutter / Gradle Java version error**: Ensure `JAVA_HOME` points to JDK 17 (`scripts\00_ENV_PATH.bat` sets this automatically).
- **Android SDK license/manifest download error behind proxy**: Pass `-Djavax.net.ssl.trustStoreType=Windows-ROOT` in `JAVA_OPTS` or use Android Studio SDK Manager.
- **Notifications delayed on Android**: Disable OEM battery optimization for TaskSync Pro and test via **More -> Notifications -> Send Test Reminder**.
