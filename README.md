# SquatBar

A lightweight, native macOS menu bar app that monitors sedentary computer use as a live heartbeat pulse icon, nudges you to stand up and do squats, and tracks daily and lifetime stats.

## Features (v0)
- **Live heartbeat pulse menu bar icon:** Pulses in place faster as health drops, flatlines at 0%, and uses a small upper-right phase dot (green → yellow → orange → red) instead of distracting full-icon color shifts.
- **Smart activity tracking:** Detects keyboard/mouse input (`CGEventSource`) and active video/presentation display-sleep assertions (`IOKit`, excluding keep-awake tools like Amphetamine/Caffeine).
- **Automatic pause & recovery:** Pauses after 3 minutes idle; recovers +1%/min after 10 minutes idle, sleep, screen lock, or offline time.
- **One-click check-in & undo:** Configurable default squat count (`1–100`, `1 squat = +5%`), with inline undo until the popover closes.
- **Daily & lifetime stats:** UTC-day exercise streak, survival streak, daily squats/sessions, screen time, and lifetime bests stored locally in `~/Library/Application Support/SquatBar/stats.json`.
- **Non-intrusive reminders:** Soft macOS system sounds at 40%, 20%, and 0% (once at 0%, no modal popups), plus a gentle 23:00 UTC daily nudge if no squats have been logged.
- **Isolated test mode (`5%/s`):** Snapshots real state on entry and restores it on exit without touching `stats.json`.

## Requirements
- macOS 13.0 (Ventura) or later
- Swift 5.9+ (Xcode Command Line Tools)

## Build, Test, and Run

```bash
# Build and run unit tests (19 tests)
swift build && swift test

# Package as a macOS .app bundle (ad-hoc signed, hidden Dock icon)
./scripts/build_app.sh

# Launch the menu bar app
open build/SquatBar.app
```

Or build and launch in one step:

```bash
./scripts/run.sh
```

To install into Applications (for Spotlight and Launch at login):

```bash
cp -R build/SquatBar.app /Applications/
open /Applications/SquatBar.app
```
