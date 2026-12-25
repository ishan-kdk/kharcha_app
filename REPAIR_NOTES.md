# Kharcha 1.0.1 — build repair

## What caused the reported errors

- `test/widget_test.dart` was a generated starter counter test. It imported
  `package:material_ui/material_ui.dart` and referenced `MyApp`, neither of which
  exists in this project. The included regression test now opens KharchaApp,
  completes guest setup, checks that the first account was stored, and opens
  the overview.
- Chrome cannot use `dart:ffi`. The previous repository imported the native
  SQLite driver from the common app code. The new conditional repository loader
  uses Drift/SQLite on Android and other native targets, and a separate
  browser-local JSON repository in Chrome. Browser records persist for the
  same origin and browser profile, but are not the native device database.
  Browser storage is not encrypted; use the browser preview for testing rather
  than sensitive real financial data. Export/restore now uses bytes so that
  browser functionality does not depend on native filesystem access.
- The Windows linker error `LNK1104: cannot open file 'atls.lib'` is a missing
  Visual Studio native build component, not an error in the Kharcha Dart app.
  If you need the optional Windows desktop target, modify your Visual Studio
  installation to add the C++ Desktop development workload and the ATL
  component matching your installed MSVC toolset. Install any components
  reported by `flutter doctor -v`, then regenerate only the Windows target
  if missing. Android and browser builds do not require Visual Studio.

## Use the corrected source

Extract this version into a **new directory**. Do not overwrite your
user data or install over an APK signed with a different signing key.
Use the included pubspec.lock rather than upgrading all dependencies.
The verification toolchain is Flutter 3.32.8 stable (Dart 3.8.1),
Android SDK 35 (also install SDK 34 for native plugins), NDK 27.0.12077973, a complete Java 21 JDK, and the bundled Gradle 8.12 wrapper. See docs/repair-verification.md for the successful APK build and test results.

From the project folder:

```powershell
flutter clean
flutter pub get
flutter analyze --no-fatal-infos
flutter test
```

For the Chrome preview (no Android emulator required):

```powershell
flutter run -d chrome
```

For Android, install Android Studio and the Android SDK plus an emulator or
connect a phone with USB debugging. Check that your phone/emulator appears:

```powershell
flutter doctor -v
flutter devices
flutter build apk --debug
```

Use the printed Android device ID with `flutter run -d <device-id>` if you
want live development instead of installing the APK. The APK output is
`build/app/outputs/flutter-apk/app-debug.apk`. Test builds use debug signing.
Do not use debug signing for an app-store release.

Cloud login/backup still requires your own Supabase project and OAuth setup.
See README.md for integration details. All guest-mode features can be used
without cloud credentials. Real Android/iOS device testing remains required
before production distribution.

