# Obol

Obol tells you what is safe to spend today. You give it your next payday, the
money you have until then and the bills due before it; it sets the bills
aside and spreads the rest over the days left. Unspent money rolls into
tomorrow.

It is a private, single-user app for Android, iOS and the web (GitHub Pages,
installable, works offline). There is no backend, no account and no
tracking: everything stays on the device. Money is shown in Kenyan shillings
(`KSh`).

This repository used to hold Salary Planner, a React PWA (v1 and v2, tags
`v1.0` and `v2.0`). v3 is a rebuild in Flutter.

## Getting started

Requires Flutter 3.50.1 (the version CI uses).

```sh
flutter pub get
flutter run -d chrome          # or an Android device, or the iOS simulator
```

## Checks

CI runs these on every push and pull request; run them before committing:

```sh
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
flutter test
```

## Builds

```sh
# Web, as deployed to https://<owner>.github.io/salary-planner/
flutter build web --release --base-href /salary-planner/ --no-web-resources-cdn --web-content-hash

# Android
flutter build apk --release --split-per-abi
flutter build appbundle --release      # for Google Play

# iOS (needs Xcode and, for devices, an Apple developer account)
flutter build ipa --release
```

**Android signing.** Release builds use the key in `android/key.properties`
when that file exists, and the debug key otherwise (fine for testing, not for
Play). Create the keystore yourself and never commit it or the properties
file; both are ignored by git:

```properties
# android/key.properties
storeFile=/absolute/path/to/obol-release.jks
storePassword=…
keyAlias=obol
keyPassword=…
```

## Deployment

`.github/workflows/deploy.yml` analyzes, tests, builds the web app and
per-ABI APKs (uploaded as a workflow artifact), and deploys GitHub Pages from
`main` only. The repository's Pages source must be **GitHub Actions**.

**CI signing.** On pushes and manual runs (never pull requests), the APKs
are signed with the release key when these repository secrets exist
(Settings → Secrets and variables → Actions):

- `ANDROID_KEYSTORE_BASE64`: the keystore, base64-encoded
  (`base64 -i ~/.android-keys/obol-release.jks | pbcopy`)
- `ANDROID_KEYSTORE_PASSWORD`: its password (store and key are the same)

CI then checks every APK carries the release certificate (SHA-256
`3b17e180…d9b3`) and names the artifact `obol-android-apks-release-signed`.
Without the secrets it warns and uploads debug-signed APKs.

## Moving data from the old app

The web app keeps the old app's storage format (schema v4), but Flutter on
the web stores its data under different browser keys, so data does not carry
over by itself. Before updating:

1. In the old app: Plan → Data → **Export backup** (in the Obol preview
   build: Settings → Your data → **Export backup**). Keep the file safe.
2. In Obol: **Restore a backup** on the welcome screen (or Settings → Your
   data → Import).

The old app's data is never deleted by the update, so it can still be
recovered from the browser if the backup step was missed.

## Rollback

1. Revert the release merge on `main` and push; Pages redeploys the previous
   build.
2. Installed web copies pick up the reverted service worker on their next
   visit.
3. The React implementation is preserved at tag `v2.0` (and `v1.0`).

## Documents

- `docs/PRD.md`: what Obol does and why
- `docs/ARCHITECTURE.md`: code structure, data, storage, web/offline
- `docs/TESTING.md`: automated and manual checks
- `docs/TASKS.md`: backlog
- `docs/archive/`: v2.1 documents, kept for reference
