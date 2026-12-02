# Halo

A check-in / check-out clock for tracking your hours. One big button, a ring that fills as you work, and totals for the week or month.

No accounts. No cloud. Your data stays on your phone.

## What it does

- **Tap to check in, tap to check out.** The ring counts through milestones (1m → 10m → 25m → 1h → 2h, then starts a new cycle) so long sessions still feel like they're moving.
- **Fix mistakes.** Forgot to check in? Edit the start time. Wrong session? Edit or delete it from the report.
- **Weekly and monthly reports**, with a per-day chart and PDF export. Weeks can start on Monday or Sunday.
- **CSV export / import.** Back up your history, open it in a spreadsheet, or move it to a new phone. Importing only adds what's missing, so re-importing the same file is harmless.
- **Updates itself.** When a new release is published here, the app offers to download and install it.

## Install

Grab the APK for your phone from [Releases](https://github.com/Enoch-Tadesse/Halo/releases/latest):

| File | For |
| --- | --- |
| `halo-*-arm64-v8a.apk` | Almost every phone from the last ~8 years. Start here. |
| `halo-*-armeabi-v7a.apk` | Older 32-bit phones |
| `halo-*-x86_64.apk` | Emulators / Chromebooks |

Android will ask you to allow installing from your browser or file manager. That's expected for apps outside the Play Store.

## CSV format

```
entry_id,date,check_in,check_out,duration_hours,duration
1764658800000000_k2j9,2026-12-02,2026-12-02T09:00:00+03:00,2026-12-02T17:30:00+03:00,8.50,08:30:00
```

Only `check_in` is required when importing. `check_out` empty means a session still running. Times like `2026-12-02 09:00` work too.

## Build

Flutter 3.x is required.

```sh
flutter pub get
flutter run
```

Release APKs, about 10 MB each:

```sh
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols
```

## Shipping an update

1. Bump `version:` in `pubspec.yaml`, e.g. `1.0.1+2`. The part after `+` must go up every release.
2. Build the release APKs with the command above, all signed with **the same key** as before. Otherwise phones refuse the update.
3. Create a GitHub release tagged `v1.0.1` and attach the APKs, keeping the ABI in the filename (`halo-v1.0.1-arm64-v8a.apk`). The app matches the file to the phone by that name.

The app compares its own version to the latest release tag on launch and offers the update if the tag is newer.

## Feedback

Use **Settings → Contact devs** in the app, or open an issue.
