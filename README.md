# SquatBar

A lightweight, native macOS menu bar app that monitors sedentary computer use as a live heartbeat pulse icon, nudges you to stand up and do squats, and tracks daily and lifetime stats.

## Features (v1.3)
- **Live heartbeat pulse menu bar icon:** Pulses in place faster as health drops, flatlines at 0%, and uses a color-coded upper-right status indicator (dot when active, `||` when paused, `+` when recovering).
- **Smart activity tracking:** Detects keyboard/mouse input (`CGEventSource`) and active video/presentation display-sleep assertions (`IOKit`, excluding keep-awake tools like Amphetamine/Caffeine).
- **Automatic pause & recovery:** Pauses after 3 minutes idle (+3% refund and grace-period death revert); recovers +2%/min after 5 minutes idle, sleep, screen lock, or offline time (only when `< 100%`, capping at 100% without clamping down overheal).
- **One-click check-in, overheal & undo:** Configurable default squat count (`1–100`, `1 squat = +5%`) with quick `-`/`+` adjust buttons, segmented diminishing-returns overheal above 100% (`1 / 4^k` per 10% band, displayed as `100% (+X%)`), and exact-state inline undo until the popover closes.
- **Daily & lifetime stats:** Front-page dual-curve Swift Chart (7D/14D/30D), UTC-day exercise/survival streaks, daily squats/sessions, screen time, and lifetime bests stored locally in `~/Library/Application Support/SquatBar/stats.json`.
- **Non-intrusive reminders:** Soft macOS sounds at 40% (`Tink` ×1), 20% (`Tink` ×2), 0% (`Pop` ×1), floating non-focus-stealing banners at 10%, 5%, and 23:00 UTC if no squats have been logged.
- **Multi-language UI:** Instant switching between English, 中文, and 日本語.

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
