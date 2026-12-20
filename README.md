# StayLit

A lightweight, zero-permission, zero-dependency macOS menu-bar utility that keeps your Mac awake via manual toggle, quick timers, per-app rules, and a Battery Guard safety brake.

## Features

- **Sleep modes:** Choose between **Display + System** (`kIOPMAssertionTypeNoDisplaySleep`) and **System Only** (`kIOPMAssertionTypeNoIdleSleep`, letting the display dim and sleep).
- **Quick timers:** `15m`, `30m`, `1h`, `2h`, or `Indefinite`, anchored to wall-clock deadlines with wake-from-sleep handling.
- **Per-app rules:** Automatically stay awake while watched apps (matched by bundle ID, tracking every running PID) are open, with optional per-app sleep mode overrides.
- **Battery Guard:** Highest-priority safety brake that pauses Keep-Awake on battery power (AC-only mode) or at/below a configured battery threshold, then resumes on power recovery.
- **Native macOS UI:** Liquid Glass popover (`NSGlassEffectView` on macOS 26+, `NSVisualEffectView` fallback on macOS 15), standard solid Settings window, follows system light/dark mode automatically.
- **Menu-bar interaction:** Left-click toggles the panel; Option-click or right-click quick-toggles manual Keep-Awake without opening the panel.
- **Launch at Login:** Uses `SMAppService.mainApp` when running the bundled `StayLit.app`.

## Design Guarantees

- **Zero permissions & public APIs only:** Uses `IOPMAssertionCreateWithName` / `IOPMAssertionRelease` directly — no private APIs, no `caffeinate` subprocess, no Accessibility or Input Monitoring prompts.
- **Safe thermal default:** Never overrides closed-lid (clamshell) sleep.
- **Strictly event-driven:** Zero background polling. App rules use KVO on `NSWorkspace.runningApplications`, Battery Guard uses `IOPSNotificationCreateRunLoopSource`, and expiry uses a single one-shot timer (with a UI countdown ticker active only while the panel is open).
- **Minimal footprint:** Zero third-party dependencies, zero network access, lazy UI window/panel allocation, and deduplicated `UserDefaults` writes only when settings change.

## Requirements

- macOS 15.0 or later (Liquid Glass surface on macOS 26+); universal binary for Apple silicon and Intel
- To build from source: Swift 6 / Xcode (a full Xcode install is needed for the universal release build)

## Install

1. Download `StayLit-<version>.zip` and unzip it.
2. Move `StayLit.app` to `/Applications` **before** the first launch. Launched straight from Downloads, macOS runs a quarantined app from a temporary read-only location (App Translocation), and Launch at Login would register that path.
3. Open StayLit. Release builds are ad-hoc signed, not notarized by Apple, so macOS blocks the first launch:
   - Open **System Settings → Privacy & Security**, scroll to the message about StayLit, and click **Open Anyway**, then confirm.
   - Or, from Terminal: `xattr -dr com.apple.quarantine /Applications/StayLit.app`
4. Click the sun icon in the menu bar to get started. Enable **Launch StayLit at Login** in Settings if you want it to start automatically.

StayLit asks for no permissions and makes no network connections.

## Build & Test

```bash
swift build
swift test
```

Unit tests inject fake power, workspace, battery, wake, and clock dependencies so `swift test` never acquires real OS power assertions.

## Bundle `StayLit.app`

```bash
./scripts/bundle.sh
```

This generates `Resources/AppIcon.icns` (if missing; pass `--regenerate-icon` to force regeneration), builds a universal (`arm64` + `x86_64`) release binary optimized for size, assembles `build/StayLit.app`, lints `Contents/Info.plist`, checks both architectures are present, and ad-hoc signs and verifies the bundle.

Set `ARCHS="arm64"` for a faster single-architecture build while iterating.

## Release

1. Bump `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist`, and add an entry to `CHANGELOG.md`.
2. Run `swift build && swift test`.
3. Package the release ZIP:

   ```bash
   ./scripts/bundle.sh --zip
   ```

   This writes `build/StayLit-<version>.zip` (created with `ditto`, so the signature is preserved) and prints its SHA-256 for the release notes.

To sign with a Developer ID certificate:

```bash
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./scripts/bundle.sh
```

## Verify Power Assertions Live

While StayLit is active:

```bash
pmset -g assertions | grep -i StayLit
```

After disabling StayLit or quitting the app, re-run the same command to confirm zero assertions remain held.

## License

MIT. See [LICENSE](LICENSE).
