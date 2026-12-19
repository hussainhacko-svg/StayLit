# AGENTS.md

Instructions for AI coding agents working on **StayLit**. Humans: see `README.md` (once added).

## What this is
A lightweight, zero-permission, zero-dependency macOS menu-bar utility that keeps your Mac awake via manual toggle, quick timers, per-app rules, and a battery guard, with selectable **Display + System** vs. **System Only** sleep prevention.

## Roadmap
- **Phase 0 — Scaffold & Core Engine (Done):** `Package.swift` (Swift 6), `StayLitCore`, `StayLit`, `StayLitCoreTests`, and the pure `StayLitEngine` state machine & rule resolver with full Swift Testing unit tests.
- **Phase 1 — System Bridges (Done):** `PowerAssertionController` (public IOKit `IOPMAssertion`), `AppRuleMonitor` (KVO on `NSWorkspace.runningApplications`), `BatteryMonitor` (`IOPSNotificationCreateRunLoopSource`), and one-shot timer scheduling.
- **Phase 2 — Menu-Bar App (Done):** AppKit `NSStatusItem` (left-click glass panel, Option-click/right-click quick toggle), Liquid Glass popover (`NSGlassEffectView` with `NSVisualEffectView` fallback), and a standard Settings window for App Rules, Battery Guard, Sleep Mode, and Launch at Login.
- **Phase 3 — Bundling & Polish:** `scripts/bundle.sh` producing `build/StayLit.app`, `SMAppService` Launch at Login verification, app icon, and menu-bar symbol states.

## Current status (updated 2026-12-20)
Phases 0, 1, and 2 are complete and tested (65 tests across 13 suites, zero warnings). **Next up: Phase 3.** `scripts/bundle.sh`, app icon, and `SMAppService` verification in a bundled `.app` remain to be done.

**Already built in `StayLitCore`:**
- `StayLitEngine`: pure state and rule resolution.
- `StayLitController` (`@MainActor`): the single coordinator. Adapters feed it events; it drives the assertion and timer. Do not duplicate this logic in adapters or UI.
- `Power/PowerAssertionController` (with `IOPMAssertionBackend` / `SystemIOPMAssertionBackend` and `PowerAssertionError`): public IOKit implementation of `PowerAssertionControlling`, releasing any existing assertion before creating a new one and releasing on `deinit`.
- `Monitors/WallClockTimerScheduler` + `SystemWakeObserver`: one-shot `TimerScheduling` anchored to wall-clock deadlines; observes `NSWorkspace.didWakeNotification` only while a deadline is active and fires/re-arms on wake.
- `Monitors/AppRuleMonitor` + `SystemWorkspaceObserver`: seeds `setRunningApps(_:)` once, then forwards `RunningApp` launch/terminate events from KVO on `runningApplications` (skipping apps without a bundle ID).
- `Monitors/BatteryMonitor` + `SystemPowerSourceObserver` + `PowerSourceParser`: seeds `updatePowerState(_:)` once, then forwards deduplicated IOPS run-loop callback updates. Failed reads are `nil` and keep the last known state.
- `Storage/UserDefaultsSettingsStore` (with `SettingsStoring` and `StayLitSettings`): `UserDefaults`-backed JSON persistence that never writes on `load()` and skips redundant writes on `save(_:)`.
- `MenuBarVisualState` and `CountdownFormatter`: pure helpers resolving the UI-facing icon state (never showing awake without a held assertion) and formatting countdown timers / quick-timer preset labels.
- `AppRuleOverrideNote`: pure helper for the panel note shown when an app rule changes the default sleep mode.
- `StayLitController.onObservedInputsChange`: display-refresh callback for power/running-app changes; `onStateChange` stays quiet for changes that do not affect `effectiveState`.
- Protocols `PowerAssertionControlling`, `TimerScheduling`, `StayLitClock` (with `SystemClock`), `WorkspaceObserving`, `PowerSourceObserving`, `SystemWakeObserving`, and `SettingsStoring`, plus fakes in `Tests/StayLitCoreTests/Fakes/`.

**Already built in `Sources/StayLit/`:**
- `StayLitApp` & `AppDelegate`: `@main @MainActor` AppKit `.accessory` entry point, minimal `NSApp.mainMenu` (Quit/Edit/Close Window shortcuts), battery-before-apps startup order, and `shutdown()` on `applicationWillTerminate`.
- `AppModel`: `@Observable` `@MainActor` bridge over `StayLitController`, `BatteryMonitor`, `AppRuleMonitor`, `UserDefaultsSettingsStore`, and `LaunchAtLoginManager`.
- `StatusController`: `NSStatusItem` with template SF Symbols for idle / display+system / system-only / paused / error states; left-click toggles glass panel, Option-click or right-click quick-toggles manual Keep-Awake.
- `GlassContainerView`, `GlassPanelController`, `PanelView`, `PanelCountdownClock`: lazily allocated borderless `NSPanel` using `NSGlassEffectView` on macOS 26+ (via `.contentView`) with `NSVisualEffectView` fallback on macOS 15; outside-click and Escape dismissal; 1-second countdown ticker runs only while open with an active timed trigger; all views released on close.
- `SettingsWindowController`, `SettingsView`, `LaunchAtLoginManager`: lazily created standard solid Settings window (General, App Rules, Battery Guard tabs), on-demand app icons without caching, and `SMAppService.mainApp` integration (disabled with notice when unbundled).

**Phase 2 checklist (ready for review):**
- [x] `StayLitCore` additions: `StayLitSettings`, `SettingsStoring`, `UserDefaultsSettingsStore` (no write on `load()`, deduplicated `save(_:)`), `MenuBarVisualState` (checks `heldAssertionMode` and `lastAssertionError` so UI never claims "awake" without a held assertion), and `CountdownFormatter`, with 11 new Swift Testing unit tests.
- [x] `StayLitApp` + `AppDelegate`: `@main @MainActor` `.accessory` AppKit entry point, minimal `NSApp.mainMenu` (`Cmd+Q`, `Edit`, `Cmd+W`), `BatteryMonitor.start()` seeded before `AppRuleMonitor.start()`, and `shutdown()` called from `applicationWillTerminate`.
- [x] `StatusController`: `NSStatusItem` with template SF Symbols for idle / display+system / system-only / paused / error; left-click toggles glass panel, Option-click or right-click quick-toggles manual Keep-Awake independently of app rules.
- [x] `GlassPanelController` + `GlassContainerView` + `PanelView` + `PanelCountdownClock`: lazily allocated borderless `.nonactivatingPanel` `NSPanel` using `NSGlassEffectView` on macOS 26+ (embedding via `.contentView`, no glass-on-glass) with behind-window `NSVisualEffectView` fallback on macOS 15; click-outside (ignoring status-button window via `windowNumber`) and Escape dismissal; 1-second countdown ticker runs only while panel is open with an active timed trigger; panel and views released on close.
- [x] `SettingsWindowController` + `SettingsView` + `LaunchAtLoginManager`: lazily created standard solid Settings window (`General`, `App Rules`, `Battery Guard`), released on `windowWillClose`; on-demand app icons without caching; `Choose App…` (`NSOpenPanel`) and `Add Running App` menu; `SMAppService.mainApp` guarded when unbundled.

**Phase 3 must know:**
- `LaunchAtLoginManager` checks `Bundle.main.bundleURL.pathExtension == "app"`; once `scripts/bundle.sh` produces `build/StayLit.app` with a proper `Info.plist` (`LSUIElement = true`, bundle identifier, `LSMinimumSystemVersion = 15.0`), verify real `SMAppService.mainApp` register/unregister and System Settings Login Items behavior.
- Verify `NSGlassEffectView` appearance, dynamic panel resizing, and `pmset -g assertions | grep -i StayLit` live against the bundled `.app`.
- Verify live: Settings opens above another frontmost app, the Launch at Login approval/cancel flow refreshes, and the macOS 15 fallback panel has rounded corners.
- App icon and any custom menu-bar symbol refinements live in Phase 3.

## Planned layout
- `Package.swift` — Swift 6, macOS target, zero third-party dependencies
- `Sources/StayLitCore/` — pure logic and protocol-backed system adapters (no AppKit UI imports)
  - `Engine/` — `StayLitEngine` state machine and `StayLitController` coordinator
  - `Power/` — `PowerAssertionController`, `IOPMAssertionBackend`, `PowerAssertionError`
  - `Monitors/` — `AppRuleMonitor`, `BatteryMonitor`, `WallClockTimerScheduler`, `PowerSourceParser`, system observers, `NotificationRegistration`
  - `Storage/` — `UserDefaultsSettingsStore`
  - `Protocols/` — `PowerAssertionControlling`, `TimerScheduling`, `StayLitClock`, `WorkspaceObserving`, `PowerSourceObserving`, `SystemWakeObserving`, `SettingsStoring`
  - `Models/` — `SleepMode`, `KeepAwakeDuration`, `ManualTrigger`, `AppRule`, `RunningApp`, `BatteryGuardConfig`, `PowerState`, `EffectiveState`, `StayLitSettings`, `MenuBarVisualState`, `CountdownFormatter`, `AppRuleOverrideNote`
- `Sources/StayLit/` — `StayLitApp`, `AppDelegate`, `AppModel`, `StatusController`, `GlassContainerView`, `GlassPanelController`, `PanelView`, `PanelCountdownClock`, `SettingsWindowController`, `SettingsView`, `LaunchAtLoginManager`
- `Tests/StayLitCoreTests/` — Swift Testing unit tests with fake power, workspace, battery, wake, and clock dependencies
- `scripts/bundle.sh` — builds `build/StayLit.app` (Phase 3)
- `.agents/rules/` — modular rules loaded automatically alongside this file

## MUST rules
Details live in `.agents/rules/`; read and follow all three files:
1. **Build and tests pass.** Run `swift build` and `swift test` before calling any change done, and report failures as they are. Unit tests must never acquire real OS power assertions.
2. **Public IOKit power assertions only.** Zero permissions, zero private APIs, no `caffeinate` subprocess, guaranteed assertion cleanup. See `.agents/rules/power-and-safety.md`.
3. **Minimal system usage & strictly event-driven.** Run with near-zero footprint: ~0% idle CPU, zero background wakeups/polling, minimal RAM (~15–25 MB), lazy UI allocation, zero GPU work when hidden, zero network calls, and disk writes only when settings change. See `.agents/rules/performance-and-events.md`.
4. **Safe thermal default.** Never override closed-lid sleep. See `.agents/rules/power-and-safety.md`.
5. **Swift 6 strict concurrency & zero third-party dependencies.** See `.agents/rules/swift-and-ui.md`.

## Decision log (do not change silently)
These choices were locked in interactively with the user. Propose changes; do not change them on your own.

| Area | Decision |
|---|---|
| App name & folder | `StayLit` (`/Users/hussainj/documents/StayLit`) |
| Triggers in scope | Manual toggle + quick timers (`15m`, `30m`, `1h`, `2h`, `Indefinite`); App-based rules (bundle ID); Battery guard (auto-pause below threshold % or on battery power) |
| Out of scope (for now) | CPU/network activity polling triggers; global keyboard shortcut; DMG/ZIP notarization & Sparkle release pipeline |
| Sleep modes | Keep Display Awake (`kIOPMAssertionTypeNoDisplaySleep`) vs. System Only / allow display sleep (`kIOPMAssertionTypeNoIdleSleep`) |
| Power API | Public IOKit `IOPMAssertionCreateWithName` / `IOPMAssertionRelease` only; no `caffeinate`, no private APIs, zero permissions |
| Event model | Strictly event-driven (KVO on `NSWorkspace.runningApplications` for app rules, `NSWorkspace` wake notification, `IOPSNotificationCreateRunLoopSource`, one-shot expiry timer only when countdown active) |
| Lid close & screen lock | Never block closed-lid sleep (safe thermal default); stay awake across manual screen lock when active |
| Tech stack & UI | Swift 6 SPM, zero third-party deps, AppKit entry point (`NSApplicationDelegate`), Liquid Glass popover (`NSGlassEffectView` on macOS 26+ with `NSVisualEffectView` fallback), standard solid Settings window, follows system light/dark mode |
| Menu-bar interaction | Left-click opens glass panel; Option-click or right-click quick-toggles manual Keep-Awake |
| Startup | Launch at login via `SMAppService` (requires bundled `.app`) |
| Quick-toggle with active app rule | Option-click / right-click toggles manual mode only; watched app rules stay independent |
| `pmset` assertion reason | Keep zero IOKit churn; a stale `pmset` reason string when triggers change under the same sleep mode is acceptable |
| Failed sleep-mode switch | Release-before-create (strictly at most one assertion); if creation fails, hold no assertion until the next event retries and show the error clearly in the UI |

## Live verification
When testing real sleep prevention on macOS, inspect active assertions without mutating system settings:
- Run `pmset -g assertions | grep -i StayLit` while StayLit is active to confirm the expected assertion type and reason string appear.
- Disable StayLit (or quit the app) and re-run `pmset -g assertions | grep -i StayLit` to confirm the assertion is released immediately with zero leaks.

## Git
Commit or push **only when the user explicitly asks**. Never rewrite history. Keep `.build/`, `build/`, and `.DS_Store` ignored.
