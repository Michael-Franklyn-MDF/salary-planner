# Obol v3: Task backlog

Branch `flutter`. One focused commit per task; each passes the checks in
`TESTING.md`. Status: `[ ]` todo, `[~]` in progress, `[x]` done, `⚑` needs
the owner.

v2/v2.1 history is in `docs/archive/` and git.

## Rebuild (done)

- [x] **M0** Parity fixtures generated from the TypeScript domain code.
- [x] **M1** Flutter project, lints, fonts.
- [x] **M2** Domain port with parity tests; `unpayBill` and `updateCycle`
  added.
- [x] **M3** Storage, backup, preferences, `AppStore` with Undo and save
  errors.
- [x] **M4** Design system: Obol tokens, light and dark, AA contrast test.
- [x] **M5** Screens: welcome, setup, Home, entry with keypad sums and
  drafts, activity, calendar, plan, bills, payday, settings, data,
  recovery. 200% text and 360×640 layouts tested.
- [x] **M6** Icons; web manifest, offline `sw.js` and the upgrade path from
  the old PWA (checked in headless Chrome); Android label, splash and
  signing config; iOS launch screen; CI for analyze, test, web and APK
  builds, Pages deploy from `main`.
- [x] **M7** React app removed; docs rewritten; v2.1 docs archived.

## Release

- [x] **R1** CI green on the `flutter` branch (run 47111000057).
- [ ] ⚑ **R2** Export a backup from the currently installed app and keep it
  safe. Do not commit it.
- [ ] ⚑ **R3** Merge `flutter` into `main`; confirm the Pages deploy.
- [ ] ⚑ **R4** On the phone: open the site (the installed app updates),
  restore the backup, check the manual list in `TESTING.md`. Tag `v3.0`.

## Next

- [ ] ⚑ Approve final privacy policy and terms (currently marked DRAFT).
- [x] ⚑ Android release keystore (kept outside the repo) and
  `android/key.properties`. Release-signed APK installed on the owner's phone.
- [ ] Sign CI's APKs with the release key (repository secrets) if they
  should install over the phone's copy; today CI's are debug-signed.
- [ ] ⚑ Play Console listing, if wanted.
- [ ] ⚑ iOS: set the Apple developer team, run on a device, TestFlight.
- [x] Run the Android build on a device (Galaxy S20+, Android 13).
- [ ] Decide whether the web app should read the old app's data directly
  (see PRD §8.3).
- [ ] ⚑ Decide whether `.agents/` and `skills-lock.json` stay in the repo.
- [ ] Widget tests for activity editing, category management and backup
  import from the welcome screen.
