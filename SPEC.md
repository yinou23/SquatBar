# Project Spec: SquatBar (macOS Menu Bar Sedentary Reminder & Squat Check-in Tool)

## 1. Overview
Build a lightweight, purely native macOS menu bar app. It monitors the user's computer usage in real time and shows sedentary level in the menu bar as a pixel character / vitality bar. Vitality starts at 100% and drains with continuous use; when it falls to a threshold, the app nudges the user to stand up and do squats in a non-intrusive way. Squats restore vitality. The app also provides daily stats.

v0 is a local single-user app with no login. Google or WeChat login for multi-user sync may be added later.

## 2. Tech Stack & Architecture
- **Language & frameworks**: Swift 5.9+, SwiftUI (using `MenuBarExtra`), AppKit (for system event listening and sound).
- **Minimum system version**: macOS 13.0 (Ventura) and later.
- **Project structure**: prefer **Swift Package Manager (`Package.swift`)** to build an executable, plus a simple packaging script (e.g. `build_app.sh`) that wraps it into a standard `.app` (with `Info.plist`, `LSUIElement = true` to hide the Dock icon), so the whole flow (build, test, run) works from the command line (`swift build` / `swift test`).
- **Dependencies**: as close to zero third-party dependencies as possible; use only native macOS frameworks (`IOKit`, `CoreGraphics`, `ServiceManagement`).

## 3. Core Timing & Vitality Logic
Poll system state every second (or every 5 seconds). Maintain a current vitality value (`vitality`, 0-100%) and today's total seconds facing the computer (`todayActiveSeconds`).

### 3.1 Active detection (vitality drains)
The user counts as at the computer when **any** of the following holds:
1. **Peripheral activity**: `CGEventSource.secondsSinceLastEventType` shows the keyboard or mouse was last used `< 180 seconds` (3 minutes) ago.
2. **Watching video / presenting**: `IOKit`'s `IOPMCopyAssertionsByProcess` shows a `PreventUserIdleDisplaySleep` power assertion (e.g. playing YouTube, fullscreen local video). Exclude assertions held by keep-awake tools such as Amphetamine / Caffeine.

### 3.2 Vitality rules
1. **Drain**: while active, -1% per minute (i.e. -1/60% per second). 100 minutes of continuous use drains 100% to 0%.
2. **Pause (hold)**: no peripheral input for `>= 3 minutes` and no display-sleep assertion → pause the timer; vitality neither drains nor recovers; the icon keeps its current state.
3. **Recover**: once the paused state has lasted `>= 10 minutes` (i.e. 10 minutes of accumulated idle time) → from the 10th minute on, +1% per minute, up to 100%.
4. **Sleep / lock (treated as away)**: listen for `NSWorkspace.willSleepNotification`, `NSWorkspace.didWakeNotification`, and the screen-lock notification (`com.apple.screenIsLocked`). On wake / unlock, reconcile by away duration: the part of the absence `>= 10 minutes` recovers at +1% per minute (capped at 100%); an absence `< 10 minutes` changes nothing.
5. **Bounds**: vitality is clamped to 0-100%. No overflow above 100%, no going below 0.

### 3.3 Squat recovery
1. 10 squats: vitality +50%.
2. 20 squats: vitality +100% (i.e. full restore, capped at 100%, no overflow).
3. Conversion: 1 squat = 5% vitality = 5 minutes of sitting.
4. A check-in adds to today's squat count and session count, recorded under the UTC date.

## 4. Menu Bar Icon & Reminders
- **Visuals**: a simple pixel-art character in the menu bar (or a vitality battery + character combo, drawn in code as an `NSImage` template image or built-in lightweight pixel frames; adapt to macOS light / dark mode).
- **Vitality stages** (aligned with the reminder thresholds):
  - `100% - 50%`: full health / energetic
  - `50% - 40%`: worried (slightly tired)
  - `40% - 20%`: time-to-squat (tired / urging)
  - `20% - 0%`: critical (battery almost empty)
  - `0%`: **dead**, icon turns red
- **Sound reminders**:
  - The first time vitality falls to 40%, if not muted, play one very soft built-in macOS sound (e.g. `NSSound(named: "Tink")` or `"Pop"`).
  - The first time it falls to 20%, play a soft sound again; same when it hits 0%.
  - If still unchecked and vitality is `<= 40%`, repeat a soft sound every 15 minutes (or just keep the icon animation to avoid disturbance).
  - Never show a modal popup that steals focus.
- **Daily reminder**: at 23:00 UTC every day, check once: if today's (UTC date) squat count is 0 and the user is currently at the computer, show one gentle reminder (icon nudge, no popup). If the user is away, skip it with no catch-up. At most once per day.

## 5. Popover UI
Clicking the menu bar icon opens a compact SwiftUI panel (~280pt wide):

1. **Status area (top)**:
   - Current vitality as a percentage progress bar (e.g. `Vitality 40%`).
   - Current continuous sitting time (e.g. `Sitting for 36 min`, minutes of continuous activity since the last pause / recovery) and a status label (e.g. `Counting` / `Counting (video)` / `Paused` / `Recovering`).
2. **Quick check-in area**:
   - Primary button: **`✅ 10 squats (+50% vitality)`**
   - Secondary button: **`20 squats (restore to 100%)`**
   - Each button shows the actual gain it will give (e.g. at 90% vitality, 10 squats only add 10%).
   - On tap: today's squat count `+10` or `+20`, session count `+1`, vitality increases accordingly, icon recovers immediately.
3. **Today & streaks**:
   - 🔥 **Exercise streak**: `X days` (a day counts if at least 1 squat was done that day)
   - 💪 **Survival streak**: `X days` (a day counts if vitality never hit 0% that day)
   - 🦵 **Squats today**: `X (Y sessions)`
   - 💻 **Screen time today**: `Xh Ym`
   - Days with no computer use at all are skipped for both streaks (neither extended nor broken).
4. **Settings (bottom)**:
   - Sound reminder toggle
   - Test mode toggle: when on, drain rate is 1% per second, so a full cycle completes in 100 seconds for testing state transitions; when off, back to 1% per minute
   - Launch at login toggle (via `SMAppService.mainApp`)
   - Quit button
   - Note: v0 drain rate is fixed at 1% per minute (i.e. the 60-minute setting). No 30 / 45 / 60 minute interval picker.

## 6. Data Persistence
- Store daily records in a local JSON file (`~/Library/Application Support/SquatBar/stats.json`) or `UserDefaults`, keyed by UTC date (`YYYY-MM-DD`, UTC): `squatCount`, `sessionCount`, `activeSeconds`, `hitZero` (whether vitality hit 0% that day).
- Each record also stores a UTC timestamp; date keys use UTC dates to avoid cross-timezone counting confusion.
- Vitality itself is persisted with `stats.json` (including a last-updated timestamp). On launch, resume from the saved value and reconcile offline recovery (the part of the offline time `>= 10 minutes` recovers at +1% per minute, capped at 100%). Vitality does not reset at midnight; it drains and recovers continuously.
- Each record keeps a `user` field, `"local"` in v0, so adding login later does not require a schema change.
- Day rollover: always compute the current UTC date when recording; when the date changes, switch today's counters to the new day (do not cache the launch day's date).
- The data model must be easy to extend later (e.g. a push-up button, custom squat counts per check-in).

## 7. Verification & Testing
- Write unit tests for the core state machine (vitality drain / pause-hold / recovery, threshold transitions 50% / 40% / 20% / 0%, squat recovery and capping, UTC day rollover, streak computation including the skip rule, the 23:00 UTC reminder condition, offline recovery reconciliation on launch). All `swift test` tests must pass.
- Keep the state machine as pure logic with no direct system API calls; isolate system sensing (`CGEventSource` / `IOKit`) behind an injectable interface so unit tests need no system-call mocks.
- Provide commands to compile and launch the app directly, so the menu bar icon is visible on macOS and test mode (1% per second, full cycle in 100 seconds) can be exercised.

## 8. Future Work (v1, optional, not committed)
- Account & sync: Google / WeChat login, cloud sync of stats and streaks (backend API + auth + database). This turns the app into a full client-server story.
- Stats view: weekly charts (Swift Charts) for squats and screen time.
- Shortcuts: App Intents support ("log 10 squats" via Siri / Shortcuts).
- CI: GitHub Actions running `swift test` on every push.
- Public release: GitHub repo with an English README, screenshots, and a release build.
