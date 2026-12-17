<p align="center"><img src="assets/logo.png" width="112" alt="Plania icon"></p>

<h1 align="center">Plania</h1>

<p align="center"><b>Your whole day in one Android app. No account, no cloud, no ads.</b><br>
Tasks, notes, calendar, habits, journal, expenses, goals and a focus timer, all stored on the phone and working without internet.</p>

<p align="center">
<a href="https://github.com/muhammadahmad545-code/plania/releases/latest"><img src="https://img.shields.io/github/v/release/muhammadahmad545-code/plania?label=Download%20APK&style=for-the-badge&color=7c3aed" alt="Download the latest APK"></a>
<a href="https://github.com/muhammadahmad545-code/plania/actions/workflows/build.yml"><img src="https://img.shields.io/github/actions/workflow/status/muhammadahmad545-code/plania/build.yml?branch=main&style=for-the-badge&label=build%20and%20tests" alt="Build and test status"></a>
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-7c3aed?style=for-the-badge" alt="MIT licence"></a>
</p>

<p align="center">
<img src="docs/screenshots/home.png" width="24%" alt="Home: tasks due today, habits and the schedule">
<img src="docs/screenshots/calendar.png" width="24%" alt="Month calendar with the day's events and tasks">
<img src="docs/screenshots/expenses.png" width="24%" alt="Monthly spending with a six-month trend and budgets">
<img src="docs/screenshots/tasks-dark.png" width="24%" alt="Tasks by category, in the dark theme">
</p>
<p align="center"><sub>Real screens from an Android emulator, filled with made-up data.</sub></p>

## Why it is interesting

- **Eight tools that know about each other.** Home puts due tasks, habits, events and focus time on one screen, one search covers everything, and the lines of a note can become tasks.
- **Repeats that stay right.** Rent on the 31st goes to 28 February and back to 31 March, a snooze moves one reminder and not the next ones, and finishing a late task skips the rounds you missed. All of it is covered by unit tests.
- **Works without opening it.** Reminders with *Mark done* and *Snooze* buttons, a home-screen widget, a Quick Settings tile and launcher shortcuts.
- **Private by design.** The only network use is the update check. Data stays out of Android's cloud backup, backups can be encrypted with AES-256-GCM, and an optional app lock uses your fingerprint, face or PIN.
- **Tested like a person would use it.** Every code change runs 71 unit and widget tests, then installs the app on an emulator and walks through tasks, reminders, notes, habits, expenses, backups, the tile and shortcuts, and a real update download.

## Install

1. Download **`plania-<version>-arm64-v8a.apk`** from the [latest release](https://github.com/muhammadahmad545-code/plania/releases/latest). It fits almost every phone from the last several years; `armeabi-v7a` is for older 32-bit phones.
2. Open it and allow the install.
3. Add your first task. There is nothing to sign up for.

New versions are offered inside the app. See the [changelog](CHANGELOG.md) for what changed.

## Features

- **Home**: today at a glance. Tasks due today and overdue, habit check-offs, today's events, focus minutes.
- **Tasks**: categories, due date and time, priority, repeat (daily to yearly, every N days, weeks or months, or chosen weekdays),
  reminders with Mark done and Snooze, subtasks, swipe to complete or delete with Undo. Open / Today /
  Upcoming / Done views with category and text filters. Completing a repeating task creates the next one with
  its subtasks (undo removes it). Task insights.
- **Reminders**: local notifications with exact alarms when allowed (inexact fallback), restored after a reboot.
- **Notes**: title, text and checklists, pinning, search, share, turn lines into tasks.
- **Calendar**: month grid with markers, day agenda with events and due tasks, all-day and multi-day events.
- **Habits**: daily check-offs, current and best streaks, a 7-day strip to fix missed days, pause or delete.
- **Journal**: entries with a mood.
- **Expenses**: expenses and income by category, monthly totals, a 6-month trend, per-category budgets,
  weekly or monthly recurring entries that can be paused.
- **Goals**: target date, milestones that drive progress (or manual progress).
- **Focus timer**: sessions of any length that survive the app closing, with an end-of-session notification.
- **Search** across everything.
- **Assistant**: a rule-based helper that answers questions about your own data (plan my day, overdue,
  week ahead, spending, habit streaks, goals, focus, mood). It matches keywords and runs on the device, with no internet and no AI model.
- **Settings**: System/Light/Dark theme, currency symbol, notification status, optional app lock
  (fingerprint, face or phone PIN), quick access help, backup export (optionally encrypted) and import, updates.
- **Quick access**: the Today widget, the New task Quick Settings tile and launcher shortcuts.

## Stack

Flutter, Riverpod, Drift (SQLite), flutter_local_notifications, local_auth, file_picker, cryptography
(pure-Dart AES-GCM and PBKDF2), a little Kotlin for the widget, tile and shortcuts, and the shared
[`basalt`](https://github.com/muhammadahmad545-code/basalt-flutter) package for the design system and updater.

## Permissions, and why

| Permission | Why |
|---|---|
| Notifications, exact alarms, run at startup | Task reminders and the focus timer alarm, restored after a reboot |
| Biometric | The optional app lock (fingerprint, face or phone PIN) |
| Internet, install packages | Checking GitHub for updates and installing them; nothing else goes online |

The widget, the tile and the shortcuts need no extra permission.

## Honest limits

- Recurring entries are added by the app itself, so an occurrence appears when Plania next runs on or
  after its day (on start, when you return to it, or at midnight while it is open). Nothing is posted
  in the background while the app is closed.
- Pausing a recurring entry skips the occurrences that fall while it is paused; resuming does not
  add them later.
- The widget keeps a snapshot for seven days. If Plania is not opened for longer than that, it asks you to open
  the app.
- A forgotten backup passphrase cannot be recovered. Unencrypted backups are plain JSON that anyone
  with the file can read.
- Reminder buttons run in the background; Plania's lists and the widget catch up the next time you open the app.
- Insights only know when a task was completed from 2.2 on; earlier completions use the time the
  task was last changed.
- Adding the tile from Settings needs Android 13+, and pinning the widget depends on the launcher;
  otherwise add them by hand.

## Updates

When Plania opens (and again after 15 minutes in the background) it checks this repository's GitHub releases. When a
newer version exists, Home shows a card that downloads the APK for the phone's processor, verifies its SHA-256 and
opens Android's installer. Settings → Updates checks on demand.

## Build

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # Drift code generation
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```

CI (`.github/workflows/build.yml`) runs analysis and tests, builds the APKs, and runs an emulator smoke test with
end-to-end checks (`scripts/smoke.sh`, `scripts/e2e.sh`). Tags `v*` publish a release, signed with the suite key from
repository secrets. The screenshots above come from `tool/demo_main.dart`, which is not part of the app.

Plania was called **LifeOS** before 2.0.1, and its package name is still `dev.basalt.lifeos`.

## Part of Basalt

Plania belongs to **Basalt**, a family of offline Android apps that share one design and one update system:
[Relay](https://github.com/muhammadahmad545-code/relay) ·
[Autopilot](https://github.com/muhammadahmad545-code/autopilot) ·
[Notivault](https://github.com/muhammadahmad545-code/notivault) ·
[Scanly](https://github.com/muhammadahmad545-code/scanly) ·
[Gymdesk](https://github.com/muhammadahmad545-code/gymdesk) ·
[Clocked](https://github.com/muhammadahmad545-code/clocked) ·
[Nearchat](https://github.com/muhammadahmad545-code/nearchat)

## Licence

[MIT](LICENSE)
