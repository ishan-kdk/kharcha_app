# Milestone status
1. Foundation: source structure, Flutter SDK-template Android/iOS projects, design tokens and reusable components, five-destination navigation. Source parsed, guest onboarding widget test passes; native device runtime not yet tested.
2. Onboarding: guest workspace setup, local account setup, optional Supabase email/Google auth and explicit guest copy. Remote auth not tested; recovery completion and automatic migration remain.
3. Financial data: immutable ledger, exact minor units, SQLite persistence adapter, validation and local isolation. Standalone domain analysis and tests pass; Drift integration test passes.
4. Daily finance: home, activity, transaction editor and delete confirmation, account CRUD and transfer form. User-facing implementation unverified on devices.
5. Financial tools: monthly category budgets, goal allocation/withdrawals and history, recurring bills and explicit payment, custom categories. Domain tests pass; background notifications and optional receipt attachments remain.
6. Reports and settings: real data charting, category summaries, date/month filters, currency filtering, themes, privacy, JSON and CSV. Domain export/restore tested; native sharing/file picker not tested.
7. Cloud: optional revision-guarded manual backup with RLS and workspace isolation; not automatic multi-device record sync. Requires Supabase user setup.
8. QA: dependencies resolved; 27 ledger checks and four Flutter tests passed. Flutter analyzer reports no errors or warnings (47 informational notices); web build completed. See repair-verification.md for Android build status.
Next: complete cloud/notification/device QA and production signing before distributing.
