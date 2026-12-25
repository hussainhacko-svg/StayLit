---
description: Event-driven architecture, zero-polling constraints, timer handling, and resource budget for StayLit
---

# Performance & Events Rules

## Zero Polling
- Never use repeating `Timer`, `DispatchSourceTimer`, or background loops to poll running apps, battery state, or system sleep state.
- Every state change must be driven by OS notifications, run-loop callbacks, user actions, or a single one-shot expiry timer.

## Event Sources
- **App Rules:** Read `NSWorkspace.shared.runningApplications` **once** at startup to seed current state, then react solely to KVO changes on `runningApplications`.
  - Do **not** use `didLaunchApplicationNotification` / `didTerminateApplicationNotification`: macOS does not post them for menu-bar-only (`LSUIElement`) or background apps, which would leave the Mac awake after such an app quits.
  - Track each instance by process ID as well as bundle ID (`RunningApp`), so quitting one copy of an app does not end its rule while another copy is running.
- **Battery Guard:** Read `IOPSCopyPowerSourcesInfo()` **once** at startup to seed current state, then react solely to `IOPSNotificationCreateRunLoopSource` callbacks.
  - If a reading fails, keep the last known state. Never treat a failed read as AC power.
- **Countdown Timers:** Schedule a single **one-shot** timer for the exact expiration deadline (`Date`). Never tick every second in the background.
  - Re-check the deadline on system wake and `NSSystemClockDidChange`, observed only while a deadline is pending.
  - Any UI countdown label refresh timer must run **only** while the popover panel is visible and must invalidate immediately when the panel closes.

## Minimal System Usage (MUST)
- **CPU & Energy Impact:** Target ~0% CPU and zero wakeups/sec when idle. No background threads, helper daemons, or repeating timers when the popover is closed.
- **Memory (RAM):** Keep resident memory minimal (~15–25 MB). Create the Settings window lazily on demand (not at launch); fetch app icons only when displaying App Rules UI rather than caching large icon maps in memory.
- **GPU & Animations:** No continuous or pulsing animations, timers, or offscreen rendering while hidden or idle; only composite the glass surface while the popover is open.
- **Disk & Network:** Zero network access. Only write to `UserDefaults` when the user actually changes a setting—never on launch, tick, or system notifications.
- **IOKit & Allocation Churn:** Avoid unnecessary allocations in event callbacks, deduplicate unchanged power-state callbacks, and only call `IOPMAssertionCreateWithName` or `IOPMAssertionRelease` when `desiredAssertionMode` actually changes — never recreate an identical assertion on unrelated notifications.
