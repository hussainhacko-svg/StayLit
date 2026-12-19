---
description: Event-driven architecture, zero-polling constraints, timer handling, and resource budget for StayLit
---

# Performance & Events Rules

## Zero Polling
- Never use repeating `Timer`, `DispatchSourceTimer`, or background loops to poll running apps, battery state, or system sleep state.
- Every state change must be driven by OS notifications, run-loop callbacks, user actions, or a single one-shot expiry timer.

## Event Sources
- **App Rules:** Read `NSWorkspace.shared.runningApplications` **once** at startup to seed current state, then react solely to `NSWorkspace.didLaunchApplicationNotification` and `NSWorkspace.didTerminateApplicationNotification`.
  - Track each instance by process ID as well as bundle ID (`RunningApp`), so quitting one copy of an app does not end its rule while another copy is running.
- **Battery Guard:** Read `IOPSCopyPowerSourcesInfo()` **once** at startup to seed current state, then react solely to `IOPSNotificationCreateRunLoopSource` callbacks.
- **Countdown Timers:** Schedule a single **one-shot** timer for the exact expiration deadline (`Date`). Never tick every second in the background.
  - Any UI countdown label refresh timer must run **only** while the popover panel is visible and must invalidate immediately when the panel closes.

## Resource Budget & Churn Avoidance
- Target idle CPU ≈ 0% and a minimal memory footprint (~15–25 MB).
- Avoid unnecessary allocations in event callbacks.
- Only call `IOPMAssertionCreateWithName` or `IOPMAssertionRelease` when the effective desired state (active/inactive or assertion type) actually changes — never recreate an identical assertion on unrelated notifications.
