# Kharcha · Expense tracker v1.0

**Make every rupee count.**

An offline-first cross-platform application built from the supplied reference layouts: **iOS Glacier Glass** (mint, blue and lavender frosted panels) and **Android Clean White** (white/light neutral background with forest-green cards). Both use the same responsive component system and financial ledger. The iOS and Android atlases contain reusable screens and many alternate state examples; this implementation generates those states from live records and does not duplicate them as static frames.

## Try immediately — no native SDK required

Extract the ZIP. In the Kharcha folder, run:

```sh
node server.cjs
```

Open http://localhost:4173 in Chrome, Edge, or Safari. Node.js is required for this local server. No packages or paid services are required for the browser version. Choose Explore the demo or Start a personal tracker. In **More > Settings > Platform design**, choose iOS or Android manually; Auto detects Android from the user agent. Install as a PWA from a supporting browser when served over localhost or HTTPS. Offline caching is enabled after the first successful load.

A separate self-contained HTML preview is also provided. Open that file directly in a desktop browser. Browser policies may limit local storage for file URLs; use the localhost version for reliable persistence.

## Build Android application

Prerequisites: Node.js compatible with the installed Capacitor CLI, Android Studio, Android SDK and JDK as required by Capacitor 7.

```sh
npm install
npm run android:setup
npm run sync
npm run android
```

In Android Studio select a connected device or emulator and Run. Use Build > Generate Signed Bundle / APK for release. The native shell is generated with the setup command. The included CSS automatically uses Android Clean White on Android; users can override it in Settings.

## Build iOS application

Requires macOS with Xcode and the iOS build tools required by Capacitor 7. From the project directory:

```sh
npm install
npm run ios:setup
npm run sync
npm run ios
```

Select an iPhone simulator or configure signing in Xcode and Run. iOS uses Glacier Glass by default. A device/release build needs Apple's signing and distribution requirements. Neither Android APK nor signed iOS IPA is included. Native shells, plugins and native share behavior have not been compiled or device-tested in this environment.

To update either native project following edits, run `npm run sync`. Native export uses Capacitor Filesystem + Share. Verify it on your devices before distribution.

## Implemented features

- Welcome setup, sample workspace and clean personal workspace.
- Overview with all-account balance, monthly income and expenses, cash flow, spending breakdown, recent activity and budgets.
- Create, edit, delete expenses/income/transfers; notes, dates and receipt attachments (image or PDF, 1 MB per receipt).
- Search and type/category/account filters; month selection; CSV export.
- Banks, cash and digital wallet records; internal transfers without changing aggregate funds.
- Monthly category budgets and warnings with progress calculated from actual expense transactions.
- Savings goals and contribution logging (tracking only, not a bank transfer).
- Recurring bill CRUD; record a payment as an expense and advance due date.
- 3/6/12-month charts, category analysis and savings rate.
- Profile, custom categories and colors, display currencies NPR/GBP/USD/INR/EUR, dark mode, private balance masking, in-app notifications, platform design.
- JSON backup/restore with validation and reset confirmation.
- Mobile touch targets, semantic form fields, keyboard navigation, focus trapping and reduced motion support.

## Data accuracy and limitations

All stored amounts are integer minor units. Balances, monthly totals and budget usage are derived from transactions. Currency selector changes display formatting only, not exchange rates. The app does not connect to real financial accounts and never sends money. Demo records are sample data, not your actual finances.

Data is saved locally through browser/WebView localStorage, not encrypted by the application; privacy masking is a visual feature, not authentication or encryption. Browser storage may be limited or cleared. Back up before use and do not store sensitive real financial records until you have reviewed storage security. Receipts use local storage and can consume its quota. Cloud sync, account authentication, biometric app lock, automatic bank feeds, OS push notifications and production security hardening are outside this release. Bill notifications are shown inside Kharcha; future due dates are advanced when users manually record a payment. Native OS/SDK testing and signing are still required.

## Tests

```sh
npm test
```

The dependency-free suite checks exact money math, transfers, monthly totals, filter/search behavior, bill date rollover, backup validation, CSV formula escaping, all principal screen markup, transaction form submission and persistence, account/budget/goal/bill flow logic, theme state and privacy behavior.

Optional real-browser QA: install Playwright and its Chromium browser, run `node server.cjs` from one terminal, then `node tests/browser-smoke.cjs` in another. This smoke test needs a real browser binary and is not part of the dependency-free suite.

## Structure

- `www/index.html`, `styles.css`: layout, two platform styles, accessibility, animations.
- `www/model.js`: data model, exact financial math, validation and serialisation.
- `www/app.js`: screen views, interactive forms, routes and persistence.
- `www/sw.js`, `manifest.webmanifest`: offline PWA.
- `native/bridge.mjs`, `capacitor.config.json`: device wrapper and native file sharing.
- `tests/`: model, render/interaction and optional browser smoke tests.

The original design source served as a specification; the UI is implemented as layout/components, not background screenshots. Android's white/green style is interpreted from the second reference. No Figma plugin or paid Figma plan is needed to run Kharcha.
