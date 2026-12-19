---
description: Swift 6 concurrency, architecture boundaries, AppKit/glass UI conventions, and testing rules for StayLit
---

# Swift, Architecture & UI Rules

## Swift 6 & Dependencies
- Use Swift 6 with strict concurrency enabled.
- Mark cross-thread value types `Sendable`; annotate AppKit/UI types `@MainActor`.
- Use `@unchecked Sendable` only with an explicit comment explaining why it is safe.
- Keep **zero third-party dependencies** in `Package.swift`.

## Architecture Boundaries
- `StayLitCore`: pure state logic plus protocol-backed system adapters. **No AppKit UI imports.**
- `StayLit`: AppKit entry point and UI only (`NSApplicationDelegate`, no SwiftUI `App`).
- Small, focused files — one concern per file.
- Add doc comments (`///`) on all public API in `StayLitCore`.

## UI & Menu-Bar Conventions
- **Popover surface:** Liquid Glass via `NSGlassEffectView` on macOS 26+ with behind-window `NSVisualEffectView` fallback on earlier macOS versions. Do not stack glass on glass; use light fills for content on glass.
- **Settings window:** Standard solid macOS window (not glass).
- **Appearance:** Follow the system light/dark mode automatically; do not add a custom appearance/theme toggle.
- **Menu-bar interaction:**
  - Left-click toggles the glass panel.
  - Option-click or right-click quick-toggles manual Keep-Awake without opening the panel.
  - Menu-bar symbol must clearly distinguish **active**, **idle**, and **paused by Battery Guard** states.

## Testing Rules
- Use **Swift Testing** (`import Testing`).
- Abstract side effects behind protocols (e.g., `PowerAssertionControlling`, `Clock`, `WorkspaceObserving`, `PowerSourceObserving`).
- Inject fakes in `StayLitCoreTests` so `swift test` is deterministic and **never** acquires real OS power assertions.
- Every change to `StayLitEngine` state transitions or rule resolution must include unit tests.
