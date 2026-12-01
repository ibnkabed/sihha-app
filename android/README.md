# Sihha for Android

The Android version of the app, with the same features and data as the iPhone version in [`../ios`](../ios). Kotlin and Jetpack Compose, `minSdk 26`, `targetSdk 36`, Android Gradle Plugin 9.5.

Build a debug APK with `./gradlew assembleDebug` (JDK 17). The release APK is signed with the author's key, which is not in the repository. GitHub Actions builds and tests it on every push.
