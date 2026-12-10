# Android Build Guide

## Debug APK
```bat
scripts\08_BUILD_DEBUG_APK.bat
```
Output: `build\app\outputs\flutter-apk\app-debug.apk`.

## Signed Release APK & App Bundle
1. Configure `android\key.properties` (see `ANDROID_SIGNING_GUIDE.md`).
2. Run `scripts\09_BUILD_RELEASE_APK.bat`.
Outputs: universal release APK, per-ABI (`arm64-v8a`, `armeabi-v7a`) APKs, and `app-release.aab`.
