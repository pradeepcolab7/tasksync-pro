# Release Process

1. Run `scripts\07_RUN_ALL_TESTS.bat` and `scripts\14_VERIFY_SECURITY.bat`.
2. Update `CHANGELOG.md` and `pubspec.yaml` version (`version: x.y.z+code`).
3. Build signed APK & AAB (`scripts\09_BUILD_RELEASE_APK.bat`) and Web (`scripts\10_BUILD_WEB_RELEASE.bat`).
4. Generate `SHA256SUMS.txt` and publish the release metadata row to `app_releases`.
