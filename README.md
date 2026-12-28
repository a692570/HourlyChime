# HourlyChime

A macOS menu bar app that chimes on the hour. Also has a built-in Pomodoro timer.

You look up and it is 4pm. This app prevents that.

![macOS 13.0+](https://img.shields.io/badge/macOS-13.0+-blue.svg)
![Swift 5.9](https://img.shields.io/badge/Swift-5.9-orange.svg)
![MIT](https://img.shields.io/badge/license-MIT-green.svg)

Current release: `v1.0.4`

## What it does

**Hourly chime:** Plays a short sound at regular intervals during your work hours. Configurable frequency: 15 min, 30 min, 1 hour, or 2 hours. Configurable work hours and days. Shows next chime time and hours remaining in your day.

**Pomodoro timer:** 25-min work sessions, 5-min short breaks, 15-min long break after 4 sessions. Live countdown in the menu bar. Skip breaks when you are in the zone.

**End of day alert:** When your work hours end, it plays a sound and shows how long you worked and how many Pomodoros you finished. It stays quiet while muted, and you can turn it off from the menu.

**Bedtime nudge:** Off by default. Turn it on from the menu and it plays an alarm at 12:20 AM.

**Menu bar only.** No dock icon, no window. Click the bell to see controls, start a Pomodoro, mute for an hour, or open settings.

## What is new in v1.0.4

- The end of day alert has its own menu option, stays quiet while muted, and no longer fires when you open the app late
- Opening the app or waking the Mac just before a chime no longer skips it
- The daily summary counts overnight shifts correctly and stops counting hours when work ends
- The menu bar Pomodoro count resets at midnight
- Rest days say "No work day today"
- Settings no longer saves the same start and end hour
- "Mute when focused" is removed. It never detected Focus

## Install

Download the zip from [Releases](https://github.com/a692570/HourlyChime/releases/latest), unzip, and drag the app to Applications.

The app is not notarized by Apple, so macOS blocks the first launch. Open it once, then go to System Settings > Privacy & Security and click "Open Anyway". On macOS 14 and earlier you can right-click the app and choose "Open".

### Build from source

```bash
git clone https://github.com/a692570/HourlyChime.git
cd HourlyChime
./scripts/build-app.sh
open dist/HourlyChime.app
```

Run the checks with `swift run HourlyChimeChecks`.

## Keyboard shortcuts

| Key | Action |
|-----|--------|
| `⌘,` | Settings |
| `⌘P` | Start Pomodoro |
| `⌘M` | Mute for 1 hour |
| `⌘T` | Test sound |
| `⌘Q` | Quit |

## Settings

Click the bell icon, then "Settings..." or press `⌘,`.

- **Days:** Pick which days to enable
- **Hours:** When to start and stop chiming
- **Frequency:** How often, 15m / 30m / 1h / 2h
- **Launch at Login:** Toggle from the menu

Preferences are stored at `~/Library/Preferences/com.abhishek.hourlychime.plist`.

## How it is built

- **SwiftUI** for the settings window
- **AppKit** for menu bar integration
- **AVFoundation** for sound playback
- **ServiceManagement** for launch at login
- **UserNotifications** for alerts

The app is split into focused files instead of one large source file.

Project layout:

```text
HourlyChime/
├── Package.swift
├── scripts/build-app.sh
├── Sources/
│   ├── HourlyChime/main.swift
│   ├── AppDelegate.swift
│   ├── AppMenuBuilder.swift
│   ├── BedtimeNudgeManager.swift
│   ├── ChimeSchedule.swift
│   ├── ChimeSettings.swift
│   ├── DailyStatsTracker.swift
│   ├── EndOfDayManager.swift
│   ├── NotificationManager.swift
│   ├── PomodoroSessionManager.swift
│   ├── SettingsView.swift
│   ├── SettingsViewModel.swift
│   ├── SettingsWindowController.swift
│   ├── SoundPlayer.swift
│   └── Formatters.swift
└── Tests/
    └── HourlyChimeChecks/main.swift
```

## Troubleshooting

**No menu bar icon:** Check the overflow area. Make sure you are on macOS 13.0+.

**No sound:** Check system volume. Try "Test Sound" from the menu. Verify you are within work hours.

**Notifications missing:** System Settings > Notifications > enable for HourlyChime.

**Uninstalling:**

```bash
killall HourlyChime
rm -rf /Applications/HourlyChime.app
rm ~/Library/Preferences/com.abhishek.hourlychime.plist
```

## License

MIT

## Author

Abhishek Sharma ([@a692570](https://github.com/a692570))
