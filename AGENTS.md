# AGENTS.md

Instructions for AI coding agents working on **StayLit**. Humans: see `README.md` (once added).

## What this is
A lightweight, zero-permission, zero-dependency macOS menu-bar utility that keeps your Mac awake via manual toggle, quick timers, per-app rules, and a battery guard, with selectable **Display + System** vs. **System Only** sleep prevention.

## Roadmap
- **Phase 0 — Scaffold & Core Engine (Done):** `Package.swift` (Swift 6), `StayLitCore`, `StayLit`, `StayLitCoreTests`, and the pure `StayLitEngine` state machine & rule resolver with full Swift Testing unit tests.
- **Phase 1 — System Bridges:** `PowerAssertionController` (public IOKit `IOPMAssertion`), `AppRuleMonitor` (`NSWorkspace` notifications), `BatteryMonitor` (`IOPSNotificationCreateRunLoopSource`), and one-shot timer scheduling.
- **Phase 2 — Menu-Bar App:** AppKit `NSStatusItem` (left-click glass panel, Option-click/right-click quick toggle), Liquid Glass popover (`NSGlassEffectView` with `NSVisualEffectView` fallback), and a standard Settings window for App Rules, Battery Guard, Sleep Mode, and Launch at Login.
- **Phase 3 — Bundling & Polish:** `scripts/bundle.sh` producing `build/StayLit.app`, `SMAppService` Launch at Login verification, app icon, and menu-bar symbol states.

## Current status (updated 2026-12-20)
Phase 0 is complete and has had a bug-fix pass. **Next up: Phase 1.** Nothing in `Sources/` touches IOKit, `NSWorkspace`, or AppKit yet, and `StayLitApp.swift` is a placeholder that prints one line.

**Already built in `StayLitCore`:**
- `StayLitEngine`: pure state and rule resolution.
- `StayLitController` (`@MainActor`): the single coordinator. Adapters feed it events; it drives the assertion and timer. Do not duplicate this logic in adapters or UI.
- Protocols `PowerAssertionControlling`, `TimerScheduling`, `StayLitClock` (with `SystemClock`), plus fakes in `Tests/StayLitCoreTests/Fakes/`.

**Phase 1 work, and what each piece connects to:**
- [ ] `Power/PowerAssertionController`: real IOKit implementation of `PowerAssertionControlling`. Follow the failure contract in `.agents/rules/power-and-safety.md`.
- [ ] `Monitors/` one-shot timer: real implementation of `TimerScheduling`. `deadline` is a wall-clock `Date`; make sure a deadline that passes during system sleep is handled on wake. Firing early is safe, because the controller reschedules.
- [ ] `Monitors/AppRuleMonitor`: seed with `setRunningApps(_:)`, then call `appDidLaunch(_:)` / `appDidTerminate(_:)` with a `RunningApp` (bundle ID **and** `processIdentifier`). Skip apps without a bundle ID.
- [ ] `Monitors/BatteryMonitor`: call `updatePowerState(_:)` with the startup reading and on every IOPS callback.
- [ ] Observer protocols and fakes for the workspace and battery monitors, with tests.

**Phase 2 must know:**
- `effectiveState` is the *desired* state. The menu-bar symbol must also check `heldAssertionMode` and `lastAssertionError`, so it never shows "awake" when no assertion is held.
- `onStateChange` fires when `effectiveState` **or** `lastAssertionError` changes, so it can fire with an unchanged state. It does not fire for the initial state; read that after `init`.
- Call `shutdown()` from `applicationWillTerminate`. It is permanent; that controller cannot be restarted.

**Open questions (ask the user; do not decide):**
- Option-click while only a watched app is keeping the Mac awake turns manual mode *on*, with no visible effect. Is that the wanted behavior?
- The assertion reason shown by `pmset` can go stale when triggers change but the mode does not, because identical assertions are never recreated. Is that acceptable?
- A failed sleep-mode switch leaves no assertion held until the next event retries. This follows from the "at most one assertion" rule; the user has been told but has not confirmed it.

## Planned layout
- `Package.swift` — Swift 6, macOS target, zero third-party dependencies
- `Sources/StayLitCore/` — pure logic and protocol-backed system adapters (no AppKit UI imports)
  - `Engine/` — `StayLitEngine` state machine and rule resolver
  - `Power/` — `PowerAssertionController` (public IOKit wrapper)
  - `Monitors/` — `AppRuleMonitor`, `BatteryMonitor`, one-shot timer scheduler
  - `Protocols/` — abstractions over power assertions, timers, and the clock
  - `Models/` — value types for sleep mode, timers, app rules, running apps, battery guard, and effective state
- `Sources/StayLit/` — AppKit entry point, `StatusController`, glass `PanelView`, `SettingsView`, `LaunchAtLogin`, `AppModel`
- `Tests/StayLitCoreTests/` — Swift Testing unit tests with fake power, workspace, battery, and clock dependencies
- `scripts/bundle.sh` — builds `build/StayLit.app`
- `.agents/rules/` — modular rules loaded automatically alongside this file

## MUST rules
Details live in `.agents/rules/`; read and follow all three files:
1. **Build and tests pass.** Run `swift build` and `swift test` before calling any change done, and report failures as they are. Unit tests must never acquire real OS power assertions.
2. **Public IOKit power assertions only.** Zero permissions, zero private APIs, no `caffeinate` subprocess, guaranteed assertion cleanup. See `.agents/rules/power-and-safety.md`.
3. **Strictly event-driven.** Zero background polling loops; idle CPU ≈ 0%. See `.agents/rules/performance-and-events.md`.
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
| Event model | Strictly event-driven (`NSWorkspace` notifications, `IOPSNotificationCreateRunLoopSource`, one-shot expiry timer only when countdown active) |
| Lid close & screen lock | Never block closed-lid sleep (safe thermal default); stay awake across manual screen lock when active |
| Tech stack & UI | Swift 6 SPM, zero third-party deps, AppKit entry point (`NSApplicationDelegate`), Liquid Glass popover (`NSGlassEffectView` on macOS 26+ with `NSVisualEffectView` fallback), standard solid Settings window, follows system light/dark mode |
| Menu-bar interaction | Left-click opens glass panel; Option-click or right-click quick-toggles manual Keep-Awake |
| Startup | Launch at login via `SMAppService` (requires bundled `.app`) |

## Live verification
When testing real sleep prevention on macOS, inspect active assertions without mutating system settings:
- Run `pmset -g assertions | grep -i StayLit` while StayLit is active to confirm the expected assertion type and reason string appear.
- Disable StayLit (or quit the app) and re-run `pmset -g assertions | grep -i StayLit` to confirm the assertion is released immediately with zero leaks.

## Git
Commit or push **only when the user explicitly asks**. Never rewrite history. Keep `.build/`, `build/`, and `.DS_Store` ignored.
