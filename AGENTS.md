# AGENTS.md

Instructions for AI coding agents working on **StayLit**. Humans: see `README.md` (once added).

## What this is
A lightweight, zero-permission, zero-dependency macOS menu-bar utility that keeps your Mac awake via manual toggle, quick timers, per-app rules, and a battery guard, with selectable **Display + System** vs. **System Only** sleep prevention.

## Roadmap
- **Phase 0 — Scaffold & Core Engine (Done):** `Package.swift` (Swift 6), `StayLitCore`, `StayLit`, `StayLitCoreTests`, and the pure `StayLitEngine` state machine & rule resolver with full Swift Testing unit tests.
- **Phase 1 — System Bridges (Done):** `PowerAssertionController` (public IOKit `IOPMAssertion`), `AppRuleMonitor` (KVO on `NSWorkspace.runningApplications`), `BatteryMonitor` (`IOPSNotificationCreateRunLoopSource`), and one-shot timer scheduling.
- **Phase 2 — Menu-Bar App (Done):** AppKit `NSStatusItem` (left-click glass panel, Option-click/right-click quick toggle), Liquid Glass popover (`NSGlassEffectView` with `NSVisualEffectView` fallback), and a standard Settings window for App Rules, Battery Guard, Sleep Mode, and Launch at Login.
- **Phase 3 — Bundling & Polish (Done):** `scripts/bundle.sh` producing `build/StayLit.app`, `scripts/generate-icon.swift` + `Resources/AppIcon.icns`, `Resources/Info.plist`, `MenuBarVisualState` symbol/tooltip centralization, status-item highlight & coalesced panel resizing, `SMAppService` approval error polish, and `README.md`.

## Current status (updated 2026-12-25)
Phases 0, 1, 2, and 3 are complete and tested (73 tests across 15 suites passing in debug and release; zero compiler warnings in a clean release build; the universal bundle step prints one toolchain notice that x86_64 is deprecated, which is harmless since both slices are stamped `minos 15.0`). `build/StayLit.app` builds as a universal (`arm64` + `x86_64`) binary, lints, signs, and verifies cleanly. Current version is 1.0.1 (1.0.0 was the first release). Release setup: `LICENSE` (MIT), `CHANGELOG.md`, `NSHumanReadableCopyright`, README Install/Release sections, and `scripts/bundle.sh --zip`. Measured idle footprint: ~13 MB physical footprint, 0% CPU, 0.0 energy impact, no further idle wakeups once startup settles, no assertion held. The x86_64 slice is verified with `lipo`/`otool` but has not been launched (no Rosetta on the dev Mac). Remaining live checks are interactive desktop checks (Liquid Glass appearance, live `pmset` toggle, Settings over another frontmost app, and System Settings Login Items toggle).

**Already built in `StayLitCore`:**
- `StayLitEngine`: pure state and rule resolution.
- `StayLitController` (`@MainActor`): the single coordinator. Adapters feed it events; it drives the assertion and timer. Do not duplicate this logic in adapters or UI.
- `Power/PowerAssertionController` (with `IOPMAssertionBackend` / `SystemIOPMAssertionBackend` and `PowerAssertionError`): public IOKit implementation of `PowerAssertionControlling`, releasing any existing assertion before creating a new one and releasing on `deinit`.
- `Monitors/WallClockTimerScheduler` + `SystemWakeObserver` + `SystemClockChangeObserver`: one-shot `TimerScheduling` anchored to wall-clock deadlines; observes `NSWorkspace.didWakeNotification` and `NSSystemClockDidChange` only while a deadline is active and fires/re-arms on either.
- `Monitors/AppRuleMonitor` + `SystemWorkspaceObserver`: seeds `setRunningApps(_:)` once, then forwards `RunningApp` launch/terminate events from KVO on `runningApplications` (skipping apps without a bundle ID).
- `Monitors/BatteryMonitor` + `SystemPowerSourceObserver` + `PowerSourceParser`: seeds `updatePowerState(_:)` once, then forwards deduplicated IOPS run-loop callback updates. Failed reads are `nil` and keep the last known state.
- `Storage/UserDefaultsSettingsStore` (with `SettingsStoring` and `StayLitSettings`): `UserDefaults`-backed JSON persistence that never writes on `load()` and skips redundant writes on `save(_:)`.
- `MenuBarVisualState` and `CountdownFormatter`: pure helpers resolving the UI-facing icon state (never showing awake without a held assertion) and formatting countdown timers / quick-timer preset labels.
- `AppRuleOverrideNote`: pure helper for the panel note shown when an app rule changes the default sleep mode.
- `StayLitController.onObservedInputsChange`: display-refresh callback for power/running-app changes; `onStateChange` stays quiet for changes that do not affect `effectiveState`.
- Protocols `PowerAssertionControlling`, `TimerScheduling`, `StayLitClock` (with `SystemClock`), `WorkspaceObserving`, `PowerSourceObserving`, `SystemWakeObserving`, `SystemClockChangeObserving`, and `SettingsStoring`, plus fakes in `Tests/StayLitCoreTests/Fakes/`.

**Already built in `Sources/StayLit/`:**
- `StayLitApp` & `AppDelegate`: `@main @MainActor` AppKit `.accessory` entry point, minimal `NSApp.mainMenu` (Quit/Edit/Close Window shortcuts), battery-before-apps startup order, and `shutdown()` on `applicationWillTerminate`.
- `AppModel`: `@Observable` `@MainActor` bridge over `StayLitController`, `BatteryMonitor`, `AppRuleMonitor`, `UserDefaultsSettingsStore`, and `LaunchAtLoginManager`. Clears transient `SMAppService` error when registration transitions to `.requiresApproval`; other login-item errors stay visible until the status changes or Settings is reopened.
- `StatusController`: `NSStatusItem` with cached template SF Symbols driven by `MenuBarVisualState.symbolName` / `.toolTip` and native button highlight synchronized with panel visibility (deferred to the next run-loop turn, because AppKit clears it when click tracking ends); left-click toggles glass panel, Option-click or right-click quick-toggles manual Keep-Awake.
- `PanelStyle`: shared panel card (`panelCard()`) and glass button (`panelGlassButton()`) styling.
- `GlassContainerView`, `GlassPanelController`, `PanelView`, `PanelCountdownClock`: lazily allocated borderless `NSPanel` using `NSGlassEffectView` on macOS 26+ (via `.contentView`) with `NSVisualEffectView` fallback on macOS 15; outside-click and Escape dismissal; coalesced next-runloop resizing via `SizingHostingView`; dynamic battery level SF Symbol in the footer; 1-second countdown ticker runs only while open with an active timed trigger; all views released on close.
- `SettingsWindowController`, `SettingsView`, `LaunchAtLoginManager`: lazily created standard solid Settings window (General, App Rules, Battery Guard tabs), on-demand app icons without caching, and `SMAppService.mainApp` integration (disabled with notice when unbundled).

**Phase 3 checklist:**
- [x] `scripts/generate-icon.swift` + `Resources/AppIcon.icns`: zero-dependency CoreGraphics/AppKit PNG-in-ICNS generator producing all 10 standard macOS resolutions (16×16 through 512×512@2x).
- [x] `Resources/Info.plist`: `com.staylit.app`, `LSUIElement = true`, `LSMinimumSystemVersion = 15.0`, `AppIcon`, `NSSupportsAutomaticTermination = false`, `NSSupportsSuddenTermination = false`.
- [x] `scripts/bundle.sh`: builds release (`-Osize`) or configurable `BUILD_CONFIG`, supports `--regenerate-icon`, `SIGN_IDENTITY`, and optional `SWIFT_BUILD_FLAGS`, stamps the real SDK version via `-platform_version` (SwiftPM otherwise records the deployment target, 15.0), writes `Contents/PkgInfo`, runs `plutil -lint`, signs, and runs `codesign --verify --deep --strict`.
- [x] Menu-bar & panel polish: centralized `MenuBarVisualState.symbolName` / `.toolTip` with unit tests, cached status-item icon updates, native status-button highlight while open, coalesced `SizingHostingView` panel resizing, dynamic battery SF Symbol in `PanelView`, and `SMAppService` `.requiresApproval` error cleanup in `AppModel`.
- [x] `README.md` added with feature overview, guarantees, build/test, bundling, and live `pmset` verification instructions.
- [x] Release prep: universal release build (`ARCHS`, default `arm64 x86_64`, verified with `lipo`), `--zip` packaging via `ditto` with SHA-256 output, MIT `LICENSE`, `CHANGELOG.md`, and README Install (Gatekeeper "Open Anyway") and Release sections.

**Interactive desktop checks (for the user):**
- Click the menu-bar icon in `build/StayLit.app` to verify Liquid Glass appearance, status-item highlight, and dynamic panel resizing when banners/active app rules appear.
- Option-click to quick-toggle manual Keep-Awake and confirm `pmset -g assertions | grep -i StayLit` shows and then clears the assertion.
- Open Settings while another app is frontmost and confirm it rises cleanly.
- Toggle Launch at Login in Settings and verify the System Settings Login Items approval/cancel flow refreshes.
- On macOS 15 (if available), verify the `NSVisualEffectView` fallback panel has rounded corners.

## Planned layout
- `Package.swift` — Swift 6, macOS target, zero third-party dependencies
- `Sources/StayLitCore/` — pure logic and protocol-backed system adapters (no AppKit UI imports)
  - `Engine/` — `StayLitEngine` state machine and `StayLitController` coordinator
  - `Power/` — `PowerAssertionController`, `IOPMAssertionBackend`, `PowerAssertionError`
  - `Monitors/` — `AppRuleMonitor`, `BatteryMonitor`, `WallClockTimerScheduler`, `PowerSourceParser`, system observers, `NotificationRegistration`
  - `Storage/` — `UserDefaultsSettingsStore`
  - `Protocols/` — `PowerAssertionControlling`, `TimerScheduling`, `StayLitClock`, `WorkspaceObserving`, `PowerSourceObserving`, `SystemWakeObserving`, `SystemClockChangeObserving`, `SettingsStoring`
  - `Models/` — `SleepMode`, `KeepAwakeDuration`, `ManualTrigger`, `AppRule`, `RunningApp`, `BatteryGuardConfig`, `PowerState`, `EffectiveState`, `StayLitSettings`, `MenuBarVisualState`, `CountdownFormatter`, `AppRuleOverrideNote`
- `Sources/StayLit/` — `StayLitApp`, `AppDelegate`, `AppModel`, `StatusController`, `GlassContainerView`, `GlassPanelController`, `PanelStyle`, `PanelView`, `PanelCountdownClock`, `SettingsWindowController`, `SettingsView`, `LaunchAtLoginManager`
- `Tests/StayLitCoreTests/` — Swift Testing unit tests with fake power, workspace, battery, wake, and clock dependencies
- `Tests/StayLitTests/` — unit tests for app-target logic (`PanelCountdownClock`)
- `scripts/bundle.sh` — builds and signs `build/StayLit.app`
- `scripts/generate-icon.swift` — generates `Resources/AppIcon.icns`
- `Resources/` — `Info.plist` and `AppIcon.icns`
- `README.md` — usage, install, bundling, release, and live verification guide
- `CHANGELOG.md`, `LICENSE` (MIT)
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
| Out of scope (for now) | CPU/network activity polling triggers; global keyboard shortcut; notarization, DMG & Sparkle release pipeline (plain ad-hoc ZIP packaging is in scope) |
| Sleep modes | Keep Display Awake (`kIOPMAssertionTypeNoDisplaySleep`) vs. System Only / allow display sleep (`kIOPMAssertionTypeNoIdleSleep`) |
| Power API | Public IOKit `IOPMAssertionCreateWithName` / `IOPMAssertionRelease` only; no `caffeinate`, no private APIs, zero permissions |
| Event model | Strictly event-driven (KVO on `NSWorkspace.runningApplications` for app rules, `NSWorkspace` wake and system clock change notifications only when countdown active, `IOPSNotificationCreateRunLoopSource`, one-shot expiry timer only when countdown active) |
| Lid close & screen lock | Never block closed-lid sleep (safe thermal default); stay awake across manual screen lock when active |
| Tech stack & UI | Swift 6 SPM, zero third-party deps, AppKit entry point (`NSApplicationDelegate`), Liquid Glass popover (`NSGlassEffectView` on macOS 26+ with `NSVisualEffectView` fallback), standard solid Settings window, follows system light/dark mode |
| Design language | Matches the sibling apps Tbaredge and WattBar. Icon: the same black-glass tile with a single white glyph (a sun), no colour. Panel: 320 pt wide, 22 pt radius, no window shadow, headline/caption header, 7% primary-fill cards with 12 pt radius, glass Settings button, caption footer |
| Menu-bar interaction | Left-click opens glass panel; Option-click or right-click quick-toggles manual Keep-Awake |
| Startup | Launch at login via `SMAppService` (requires bundled `.app`) |
| Release distribution | Ad-hoc signed, non-notarized universal ZIP (`scripts/bundle.sh --zip`) with Gatekeeper "Open Anyway" instructions; MIT license; copyright "StayLit contributors" |
| Quick-toggle with active app rule | Option-click / right-click toggles manual mode only; watched app rules stay independent |
| `pmset` assertion reason | Keep zero IOKit churn; a stale `pmset` reason string when triggers change under the same sleep mode is acceptable |
| Failed sleep-mode switch | Release-before-create (strictly at most one assertion); if creation fails, hold no assertion until the next event retries and show the error clearly in the UI |

## Live verification
When testing real sleep prevention on macOS, inspect active assertions without mutating system settings:
- Run `pmset -g assertions | grep -i StayLit` while StayLit is active to confirm the expected assertion type and reason string appear.
- Disable StayLit (or quit the app) and re-run `pmset -g assertions | grep -i StayLit` to confirm the assertion is released immediately with zero leaks.

## Git
Commit or push **only when the user explicitly asks**. Never rewrite history. Keep `.build/`, `build/`, and `.DS_Store` ignored.
