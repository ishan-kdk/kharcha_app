# Kharcha 1.0.1+2 verification

Toolchain: Flutter 3.32.8 stable / Dart 3.8.1; OpenJDK 21; Gradle 8.12; Android SDK 35 plus SDK 34 for native plugins; NDK 27.0.12077973.

## Completed checks

| Check | Result |
|---|---|
| Dependency resolution, pinned lockfile | Passed |
| `flutter analyze --no-fatal-infos` | Passed; 0 errors, 0 warnings, 47 informational lint notices |
| `flutter test` | Passed, four tests; includes 27 ledger checks, native SQLite persistence, browser repository persistence and guest onboarding |
| `flutter build web --no-pub` | Passed |

The browser preview uses local JSON storage, separate from the native SQLite database. It is not encrypted. The browser test exercises its repository; no interactive browser or physical-device QA is claimed. SQLite test execution on the Linux build host used the system SQLite library; Android bundles SQLite through sqlite3_flutter_libs.

## Remaining deployment work

- Test native app launch, transaction flow, persistence after restart, native file sharing, backup and restore, and device-specific layouts on a physical Android phone or emulator.
- Cloud authentication and backup need a configured Supabase project; no backend credentials are embedded in the guest build.
- Windows desktop is optional and needs the Visual Studio ATL matching the C++ toolset. Chrome and Android do not need ATL.
- iOS requires macOS, Xcode and signing; no iOS build was performed.
- Debug signing is for testing only. Complete real-device and production security QA before distribution.

## Android APK result

`flutter build apk --debug --no-pub` completed successfully (Gradle `assembleDebug`, 302 actionable tasks). Delivered separately as `Kharcha_v1.0.1_Debug.apk`, about 100 MiB.

- Android package: `com.kharcha.app`; version name `1.0.1`; version code `2`.
- Minimum SDK 21, target/compile SDK 35; ABIs arm64-v8a, armeabi-v7a, x86 and x86_64.
- `apksigner verify --verbose --print-certs`: verified, APK Signature Scheme v2 and v1, Android debug certificate. The standard v1 META-INF metadata warnings do not invalidate v2 signing.
- `aapt dump badging`: confirmed package, launch activity, version and ABIs.
- ZIP archive integrity check: passed. Native Flutter and SQLite libraries present.
- APK SHA-256: `08ef92467e576e368edf7600153d8805f3b7d2b4d08be0f4001e9746f5448ec1`.

Install on an Android device for acceptance testing. This is a genuine debug-signed APK, not a Play Store release or evidence of physical-device testing.
