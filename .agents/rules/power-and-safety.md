---
description: Power assertion API boundaries, lifecycle safety, thermal rules, and rule precedence for StayLit
---

# Power & Safety Rules

## Public IOKit Assertions Only
- Prevent sleep exclusively using public IOKit power management APIs:
  - `IOPMAssertionCreateWithName`
  - `IOPMAssertionRelease`
- Supported assertion types:
  - **Keep Display Awake:** `kIOPMAssertionTypeNoDisplaySleep`
  - **System Only (allow display sleep):** `kIOPMAssertionTypeNoIdleSleep`
- Always pass a clear, human-readable assertion reason string identifying StayLit and the active reason (e.g., `StayLit: Active keep-awake`).

## Forbidden APIs & Patterns
- Do **not** load private frameworks or private symbols.
- Do **not** spawn `caffeinate` or any other subprocess to prevent sleep.
- Do **not** shell out to `pmset` for writes.
- Do **not** require root privileges, Accessibility, Input Monitoring, or any other macOS privacy permission.

## Assertion Lifecycle Invariants
- Hold **at most one** active `IOPMAssertionID` in StayLit at any time.
- When switching sleep mode (e.g., Display Awake ↔ System Only), cleanly replace the assertion so the old `IOPMAssertionID` is never leaked.
- `PowerAssertionControlling.activate` must release the old assertion **before** creating the new one. If creation fails, it must throw with nothing held and `activeMode == nil`. The controller retries on the next event; do not add a retry loop.
- Release any active assertion immediately on:
  - Manual turn-off
  - Quick timer expiration
  - Last matching watched app quitting (when no manual/timer trigger is active)
  - Battery Guard tripping
  - `applicationWillTerminate`

## Thermal & Screen Lock Safety
- Never override or attempt to prevent closed-lid sleep (clamshell sleep). Keep macOS's default thermal safety behavior intact.
- Staying awake across a manual screen lock is allowed when StayLit is active.

## Rule Precedence & Conflict Resolution
1. **Battery Guard (highest priority safety brake):** When tripped (either running on battery while "AC only" is enabled, or battery charge is at or below the configured threshold percentage while unplugged), StayLit immediately releases any active assertion and exposes a clear **Paused by Battery Guard** state. When power recovers (plugged into AC, or charged above the threshold), eligible active triggers (manual/timer or running watched apps) resume cleanly.
2. **Manual toggle/timer OR App Rules:** Unless paused by Battery Guard, StayLit stays awake whenever **either** manual/timer Keep-Awake is active **or** at least one configured watched app (by bundle ID) is running.
