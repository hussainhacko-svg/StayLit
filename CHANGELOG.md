# Changelog

All notable changes to StayLit are documented here. Versions follow [Semantic Versioning](https://semver.org).

## [1.0.1] - 2026-12-25

### Fixed
- Quick timers now end on time when the system clock jumps forward while they are running.
- Switching to another quick timer no longer briefly shows an extra second (such as `15:01`).
- Corrected memory ownership of the power source name read from IOKit.
- Running the tests no longer leaves empty preference files in `~/Library/Preferences`.

## [1.0.0] - 2026-12-21

First public release.

### Added
- Manual Keep-Awake toggle with quick timers (`15m`, `30m`, `1h`, `2h`, `Indefinite`), anchored to wall-clock deadlines and re-checked on wake.
- Per-app rules: stay awake while watched apps (by bundle ID) are running, with optional per-app sleep-mode overrides.
- Battery Guard: pauses Keep-Awake on battery power or at/below a battery threshold, and resumes when power recovers.
- Two sleep modes: **Display + System** and **System Only** (lets the display sleep).
- Menu-bar panel with Liquid Glass on macOS 26+ and a vibrancy fallback on macOS 15; Option-click or right-click quick-toggles Keep-Awake.
- Settings window (General, App Rules, Battery Guard) and Launch at Login via `SMAppService`.
- Universal (Apple silicon + Intel) app bundle and `scripts/bundle.sh --zip` release packaging.

### Guarantees
- Public IOKit power assertions only: no private APIs, no `caffeinate`, no privacy permissions.
- Never overrides closed-lid sleep.
- Strictly event-driven: no polling or repeating timers while idle (about 13 MB footprint, 0% CPU).
