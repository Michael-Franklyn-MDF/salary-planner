# Copilot instructions for Obol (v3, Flutter)

## Project context

Obol is a single-user budgeting app for Android, iOS and the web (GitHub
Pages). It turns the money until payday into a daily "safe to spend"
figure after setting bills aside. No backend, no accounts, no analytics:
all data stays on the device.

Read these before changing anything:

- `docs/PRD.md`: what Obol does and why
- `docs/ARCHITECTURE.md`: structure, data, storage, web/offline
- `docs/TESTING.md`: checks
- `docs/TASKS.md`: backlog

The React versions (v1, v2) are at tags `v1.0` and `v2.0`; v2.1 documents
are in `docs/archive/`. Do not edit those.

## How to work

- One task from `docs/TASKS.md` at a time. State it before starting.
- Write tests first for anything in `lib/domain` and `lib/data`.
- If a task has an open design or product choice, stop and ask the owner,
  with 2 or 3 concrete options.
- After each task, summarize briefly: what changed, which files, how to test
  it, what is next. Update `docs/TASKS.md` and any doc whose subject changed.
- Preserve unrelated work already in the working tree.

## Commands

```
Install:   flutter pub get
Run:       flutter run -d chrome   (or a device / simulator)
Format:    dart format lib test tool
Analyze:   flutter analyze
Test:      flutter test            (one file: flutter test test/path_test.dart;
                                    one test: flutter test --plain-name "name")
Web build: flutter build web --release --base-href /salary-planner/ --no-web-resources-cdn --web-content-hash
```

## Code rules

- Flutter 3.50: import Material from `package:material_ui/material_ui.dart`,
  not `package:flutter/material.dart`.
- `analysis_options.yaml` is strict (casts, inference, raw types). Keep
  `flutter analyze` clean; no `dynamic` calls.
- `lib/domain` is pure Dart: no Flutter imports, no `DateTime.now()` inside
  (pass "today" in as `YYYY-MM-DD`).
- State goes through `AppStore` (`lib/data/app_store.dart`). Screens read it
  with `context.store` and never write storage directly.
- Do not add packages without asking. Current set: `go_router`,
  `shared_preferences`, `file_selector`, `share_plus`, `material_ui`.
- Colours, spacing, radii and text styles come from `lib/ui/theme/tokens.dart`.
  No hard-coded colours in widgets.
- Plain, readable code. Comment the why, not the what.

## Data safety (most important)

- Never delete or reset user data except through "Clear all data", which
  asks first and offers Undo.
- Never write storage if loading or migration fails. Show the recovery
  screen instead.
- Keep the storage key `salary-planner-v1` and the JSON format compatible
  with the old app, so backups move both ways.
- Any change to the data shape needs a new `schemaVersion`, a migration in
  `lib/domain/migrate.dart` and fixture tests.
- Calculation results must stay identical to the parity fixtures in
  `test/fixtures/parity/`. Changing a result needs the owner's approval and
  new fixtures.
- Never commit real figures, backups, keystores or `key.properties`.

## Dates and money

- Amounts are KES numbers. Round with `roundMoney` after summing; format
  with `formatMoney`.
- Dates are `YYYY-MM-DD` local dates (`lib/domain/dates.dart`). Weeks start
  on Monday.

## Design rules

- Tap targets at least 48 dp. WCAG AA contrast in light and dark (the
  contrast test enforces the token pairs).
- Follow the system text size and reduced motion. New screens must pass
  the 200%-text overflow test on a 360×640 phone.
- Phone layout first; content max width 560, two columns from 840.

## Web rules

- Keep `web/sw.js`, `manifest.json`, `scope: './'` and
  `start_url: './index.html'`, so installed copies update in place.
- Build with `--web-content-hash`: `sw.js` relies on hashed file names.
- After web changes, check: loads offline after one visit, an older install
  updates without a blank screen, no console errors.

## Git

- One focused commit per task. Prefixes: `feat:`, `fix:`, `style:`, `test:`,
  `refactor:`, `docs:`, `chore:`.

## Definition of done

- Format, analyze and tests pass; the web build succeeds.
- Works on a phone-sized and a desktop window, light and dark, at large
  text.
- Existing data still loads; works offline.
- `docs/TASKS.md` updated.
