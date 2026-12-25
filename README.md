# KHARCHA — Glacier Glass 1.1.1
A local-first personal finance tracker for Android, with Flutter source for iOS and a web preview. This upgrade retains the user's Glacier Glass design direction and the earlier application's ledger data model while improving usability, reliability, privacy and daily workflows.


**Appearance:** Settings → Appearance → Glassify effect. Turn it on for Glacier Glass or off for Android Material UI. System/Light/Dark is independent; the device remembers your style. See `docs/UPGRADE_1.1.1.md`.

## Start here

- Install the separately provided **Kharcha_v1.1.1_Debug.apk** on an Android phone for hands-on evaluation.
- Or extract this source archive, open the `kharcha` folder and use Flutter.
- On first launch, choose **Continue as guest** to create a personal workspace or **Explore demo** to try a separate sample workspace. No cloud account is required for local expense tracking.
- If Android reports an incompatible update because an earlier APK was signed with a different development key, first create a JSON backup in the old app. Uninstall only after verifying that backup, then install this APK and restore the backup. Uninstalling removes local data.

## Build and test from source

Tested with Flutter 3.32.8, Dart 3.8.1, JDK 21, Android SDK 35, Android NDK 27.0.12077973 and Gradle 8.12. Install Flutter and Android Studio; ensure `flutter doctor -v` confirms the toolchain.

```sh
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter run
flutter build apk --debug
flutter build web
```

Android output: `build/app/outputs/flutter-apk/app-debug.apk`. The supplied APK is a debug-signed development build, not Play Store-ready. Configure your own production signing key, package identity and release pipeline before public distribution. Never commit keystores or secret keys.

iOS requires macOS, Xcode, CocoaPods and appropriate signing. The source includes native iOS credential and reminder integrations and the OAuth URL scheme; iOS compilation and testing have not been performed in this Linux build environment.

## What is included

- Guest onboarding, isolated demo mode, profiles and guest-to-account migration.
- Overview, transaction history, filters and date ranges, expense/income/transfer entry, transaction details, optional image receipts, account and category management.
- Budget tracking, savings goals, allocation progress, recurring bills, payment history, guarded reversal, due notifications and optional end dates.
- Currency-specific summaries, spending breakdown, cash flow and account-balance history, month comparisons and date-specific analytics.
- Persistent native SQLite, browser-local preview, JSON backup and restore, CSV export.
- Financial privacy masking, native device-credential access gate, generic local bill notifications, optional email/Google auth and automatic conflict-aware cloud snapshot sync.

## Financial and privacy model

Amounts use integer minor units. Accounts derive their balances from opening balances and posted movements; transfers do not count as income or expenditure. Reports select a currency instead of silently summing or converting currencies. Savings allocations are independent of account balances. The application validates relationships, dates and amounts before atomic storage. Native writes update changed records in a transaction.

Receipt images are optional JPEG, PNG or WebP, up to 1 MiB each, with a 12 MiB workspace cap. Images and financial records are included in JSON backups. Exported files are plaintext; treat them as sensitive. Native SQLite is not independently encrypted. The device lock uses device credentials, not a custom application PIN. Guest and demo data are distinct. Browser storage is not secure storage for production financial use. Notification times are approximate and depend on OS permission and device policies; supported reminder planning is capped at 48 pending occurrences.

## Optional Supabase integration

1. Create a Supabase project and execute `supabase/migrations/001_workspace_backups.sql` followed by `002_workspace_validation.sql`.
2. Enable Email authentication and, if desired, enable Google OAuth with your own provider credentials. Add `com.kharcha.app://login-callback` to allowed redirect URLs; configure hosting redirects for the browser version separately.
3. Configure the app at build/run time:
   ```sh
   flutter run --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR-PUBLIC-ANON-KEY
   ```
   Use only the public anon/publishable key, never a service-role key. The delivered APK does not embed cloud credentials.
4. Open **More → Settings → Account & cloud backup**. Sign in or register, open the isolated account workspace, or explicitly copy guest data to a new account. Guest data remains intact.
5. Local changes are queued for automatic synchronization while the application runs. The client maintains a durable baseline and revision-checked snapshots, merges independent record changes and deletions, exposes conflicts for explicit resolution and retries interrupted sync. Manual upload/restore are also available.

Cloud setup, auth callbacks, RLS behavior and remote sync need integration testing on a real Supabase project. This is revision-based workspace replication, not a normalized server-side per-record database or a continuously running background service.

## Code structure

- `lib/main.dart` — onboarding, routing, application shell and credential gate.
- `lib/app/design.dart` — theme, reusable Glacier Glass components, responsive layout.
- `lib/features/` — screen, form and settings workflows.
- `lib/core/ledger.dart` — financial calculations, data validation, backup/export.
- `lib/core/store.dart`, `lib/core/sync_merge.dart` — state, persistence coordination, and cloud merge.
- `lib/core/sqlite_repository.dart`, `lib/core/database_*.dart` — native and web storage.
- `lib/core/device_services.dart`, `android/`, `ios/` — OS integrations.
- `test/` — domain, SQLite, browser repository and mobile widget regression tests.
- `supabase/migrations/` — cloud schema and validation.
- `docs/UPGRADE_1.1.md` — release changes, verified checks and remaining release work.

Earlier v1.0.1 documentation is retained for historical context; this README and UPGRADE_1.1.md supersede its status statements.
