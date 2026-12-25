# Kharcha 1.1.0 (build 3) — upgrade notes

## UI/UX and interaction
- Preserved Glacier Glass design identity with stronger foreground contrast, consistent rounded surfaces, spacing, hierarchy and category cues.
- Overview prioritizes total balance, income, expenses and high-frequency record actions. Privacy masking is immediately accessible. Month comparison figures and actual report data replace static sample visualization.
- Labeled bottom navigation, an explicit central Add action, bounded scrolling on small screens and adaptive native iOS date selection.
- Amount-first entry forms, date grouping and filtering, custom report ranges, contextual transaction details, and visible empty-state calls to action.
- Separate demo data gives users a reversible way to learn the app without introducing fabricated entries into their own financial records.

## Functionality and reliability
- Backward-compatible optional image receipt attachments; validated file signatures, limits and JSON backup inclusion.
- Budget, goals, savings allocations, bill management and guarded payment reversal preserve financial and relational integrity.
- Optional per-bill reminders and recurrence end dates, native Android reminder receiver with reboot scheduling, native iOS local notification implementation, and device-credential gate.
- Incremental SQLite writes rather than rewriting all records; atomic transactions; separate guest, demo and account workspaces.
- Optional automatic cloud snapshot sync with durable revision baseline, record-ID three-way merging (including deletions), explicit conflict handling, retry, safe guest migration and password recovery.
- Cash-flow and balance history honor selected date ranges and currencies. No invented exchange rates.

## Important limitations and deployment decisions
- Native device access and OS reminder code compile for Android but require real-device permission, lock/lifecycle and scheduling tests. Android reminders are inexact, at local-device 9 AM, and dependent on device scheduling policies. iOS source is supplied but not compiled on macOS.
- Guest workspace fully usable offline; cloud auth/sync needs project credentials, both SQL migrations and live integration testing. Sync runs while app is active; no background-sync delivery promise.
- Native financial database and JSON/CSV exports are not independently encrypted. Device access gating and secure session storage are not substitutes for database encryption.
- Monthly budgets and standard daily/weekly/monthly/quarterly/yearly bill recurrence are supported; arbitrary recurrence interval and other budget cycles are future improvements.
- Debug signing is used for the supplied evaluation APK. Production release signing, full security/accessibility review, high-volume benchmarking and phone acceptance tests remain necessary.
- The original user's design materials informed the visual system and flows; the implementation is an improved functional interpretation, not a pixel-for-pixel replica of all 122 reference pages.

## Verification
See `verification-1.1.txt` for final compilation and automated-test results.
