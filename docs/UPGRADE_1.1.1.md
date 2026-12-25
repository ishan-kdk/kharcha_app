# Kharcha 1.1.1 — appearance controls

## Using the feature
1. Open Settings from the profile button or More.
2. Under Appearance, use **Glassify effect**.
   - Enabled: Glacier Glass (the familiar gradients, translucent cards and floating custom navigation).
   - Disabled: Android-style Material 3 (solid tonal surfaces, Material cards, forms, app bar and bottom navigation).
3. Choose System, Light or Dark under **Colour mode** independently of the style.

Changes apply app-wide without closing the app. The style defaults to Glacier Glass for new/existing installations and is stored in SharedPreferences on the device, not in the financial ledger, cloud synchronization, demo workspace or JSON financial backup. Switching workspace or restoring a financial backup will not reset it.

The native-style option uses Flutter Material 3 components; it is not a separate Kotlin-native app. The style choice also works in Flutter's other supported environments. Financial data, transactions, receipts, budgets, goals, bills and accounts are unchanged.

## Implementation
- `lib/app/appearance.dart`: persisted device-level preference and async save controller.
- `lib/app/design.dart`: theme extension, Android Material theme, shared conditional backgrounds and cards.
- `lib/main.dart`: app-wide theme and standard Android Material navigation.
- `lib/features/settings.dart`: prominent appearance switch and independent colour mode.
- `test/appearance_test.dart`, `test/widget_test.dart`: persistence, switch, navigation, dark-mode independence and data integrity coverage.

All earlier deployment caveats still apply: debug-signed evaluation APK, cloud configuration and live integration testing required, iOS and physical-device testing remain pending.

## Verification
Flutter 3.32.8 / Dart 3.8.1: all 14 automated regression tests passed. Static analysis reported no errors or warnings (informational lints remain). Test-rendered 390×844 sample settings and dashboard images for both styles are included in `docs/appearance-preview/`. They are widget-rendering captures with demo data, not physical phone captures. Android installation/device acceptance testing remains pending.
