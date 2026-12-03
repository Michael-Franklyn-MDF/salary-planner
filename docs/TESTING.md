# Testing Obol

## Automated (CI runs these on every push and pull request)

```sh
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
flutter test
```

What the suite covers:

- `test/domain/parity_test.dart`: domain results identical to the old
  TypeScript app (summary, calendar, cycle, migration, formatting), from
  `test/fixtures/parity/`.
- `test/domain/cycle_test.dart`: pay-cycle rules (reserving, paying,
  undoing, rollover, editing without restarting).
- `test/data/storage_test.dart`: empty storage; stored v1 data migrates
  (every schema is covered by the parity fixtures); the pre-migration backup
  is written once; corrupt or too-new data fails without writing; saves,
  failed saves and retry; Undo; categories; paying bills inside and outside
  the cycle; backup round trip and invalid files; theme stored apart.
- `test/widgets/flows_test.dart`: welcome, onboarding, add expense with
  Undo, keypad sums, drafts, marking a bill paid, calendar, plan add and
  validation, theme, payday rollover, the save-failure banner, the wide
  layout, the expense screen on a 360×640 phone, and no overflow at 200%
  text on every main screen.
- `test/widgets/contrast_test.dart`: WCAG AA for every text and background
  pair in both themes.

Use dummy data only. Never commit real figures or backup files.

### Visual review

`tool/screenshots_test.dart` renders the main screens with the real fonts:

```sh
FLUTTER_ROOT=$(dirname $(dirname $(which flutter))) \
  flutter test tool/screenshots_test.dart --dart-define=OUT=/some/folder
```

## Manual checks

### Web (Chrome, then Safari on iPhone)

1. Serve a release build under `/salary-planner/` (see README) and open it.
   No console errors.
2. DevTools → Application: manifest has no errors; `sw.js` is active.
3. Reload once, go offline, reload again: the app opens.
4. **Upgrade path**: with the old app installed (or its `sw.js` registered),
   deploy the new build and open the site once. It switches to Obol without
   a blank screen, and only the `obol-v3` cache remains.
5. Resize narrow and wide: dock on phones, navigation rail from 840 px.

### Phone (installed web app, Android build, iOS)

1. **Data move**: export a backup from the old app, restore it in Obol.
   Plan items, spending and the pay cycle are all there, and "Safe to spend
   today" matches the old app on the same day.
2. **Persistence**: add a spend, close the app fully, reopen. It is there.
3. **Offline**: airplane mode, reopen. The app and fonts load.
4. **Light and dark**: switch the system theme. Both look right, including
   the launch screen; no white flash.
5. **Large text**: largest system text size. Nothing is cut off; the
   keypad and Add button are reachable.
6. **Payday**: on payday, confirm income and start the next cycle; unpaid
   bills carry over.
7. **Backup round trip**: export, clear all data, import. Everything
   returns.
8. **Back button** (Android): goes back through screens and leaves the app
   from Home.

## Release gate

Do not tag a release until the automated checks pass, web checks 1–4 and
phone checks 1–4 pass, and `docs/TASKS.md` is updated.
