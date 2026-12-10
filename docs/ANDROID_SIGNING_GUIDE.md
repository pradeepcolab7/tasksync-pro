# Android Release Signing Guide

1. Generate a release keystore (store it safely outside the repository; never commit `.jks` files):
   ```powershell
   keytool -genkey -v -keystore tasksync-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias tasksync
   ```
2. Create `android/key.properties` (gitignored):
   ```properties
   storePassword=YOUR_STORE_PASSWORD
   keyPassword=YOUR_KEY_PASSWORD
   keyAlias=tasksync
   storeFile=../../release/tasksync-release.jks
   ```
3. Back up the keystore and passwords in an encrypted password manager. Losing the keystore prevents signing future updates for the same package ID.
