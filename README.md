# Sunny Days Budget

A bright, friendly budgeting app for people paid weekly and living payday to payday.
It tells you what's **safe to spend today**, splits big bills into weekly bites, and keeps money feeling happy rather than scary.

## Phase 1 (this version)

- First-run setup: pay frequency, payday, usual pay, bills, weekly savings
- Weekly bill smoothing (monthly × 12 ÷ 52, yearly ÷ 52)
- Safe to spend today and this week, with days to payday
- Can I afford it? – yes / tight / maybe after payday
- Quick add spending (card or cash, 6 categories), swipe to delete with undo
- Edit this week's pay for overtime or short weeks
- 5-payday month banner
- Backup and restore (copy / paste)
- Everything stored on the phone only

Still to come in Phase 1: PIN / fingerprint lock.

## Getting the app on your phone

Every push to `main` builds an APK in the cloud (see `.github/workflows/build-apk.yml`).

1. Open this repo's **Releases** page on your phone.
2. Tap `weekly-budget.apk` on the latest release to download it.
3. Open the download. The first time, Android asks you to allow installs from your browser: allow it.
4. Later builds install over the top and keep your data.

The APK is signed with a shared test key from `ci/debug.keystore`. It is fine for testing only.
Publishing on Google Play needs a separate private upload key, which must never be committed.

## Code layout

- `lib/budget_engine.dart` – all the budget maths (pure Dart, unit tested)
- `lib/models.dart` – saved data (money is always whole pence)
- `lib/app_state.dart` – app state and saving to the phone
- `lib/theme.dart`, `lib/widgets.dart` – the bright chunky look and the coin character
- `lib/screens/` – setup, home, quick add, can I afford it, bills, settings
- `test/` – tests run on every build

App icon: `branding/android/res` (copied in by the build), drawn by `tools/draw_icon.py`.

Fonts: Fredoka and Nunito, SIL Open Font License (see `assets/fonts/`).
