# Changelog

## [1.1.0] - 2027-01-01

### Fixed
- **AudioContext leak:** replaced one context per `<video>` with a single shared page-level `AudioContext` (Chrome's ~6-context limit previously broke effects after a few videos).
- **Shared `irTimer`:** debounced impulse-response generation now updates all active graphs; one shared IR buffer replaces per-video random noise generation.
- **DOM performance:** `MutationObserver` now reacts only to added/removed `<video>` nodes with a 60 ms debounce instead of running `querySelectorAll('video')` on every YouTube DOM mutation.
- **Storage write spam:** slider saves are debounced (120 ms) to respect `chrome.storage.sync` quotas.
- **YouTube volume & mute:** synced via `volumechange` into a per-video output gain node.
- **CPU while reverb is off:** convolver buffer is set to `null` instead of processing silence.
- **Clipping:** added a `DynamicsCompressorNode` master limiter and tightened wet-mix / feedback limits.
- **Presets:** all presets are now complete so switching never leaves stale bass/echo values behind.
- **Cleanup:** graphs and `volumechange` listeners are disposed when videos leave the DOM, and the AudioContext closes on `pagehide`.
- **Settings validation:** values loaded from `chrome.storage.sync` are clamped to safe ranges.

### Added
- `defaults.js` shared between content script and popup (single source of truth).
- `service_worker.js` with `Ctrl+Shift+E` quick toggle.
- Accessible slider labels/aria-labels, value units, active-preset highlight, and storage error status.
- Optimized icon set (`icon16/48/128.png`) and a clean vector `assets/banner.svg`; README now displays the banner (~92 KB of assets total vs ~5.9 MB before).
- CI workflow (`.github/workflows/ci.yml`), issue templates, `CONTRIBUTING.md`, `.editorconfig`, expanded README troubleshooting.

### Changed
- Unified branding to **Equalizer for YouTube** and license copyright to **MRX7014**.

## [1.0.0] - 2026

- Initial Manifest V3 release with echo, reverb, bass controls and 10 presets.
