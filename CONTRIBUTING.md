# Contributing to Equalizer for YouTube

Thanks for helping improve the extension!

## Checks before opening a PR

```bash
node --check defaults.js
node --check content.js
node --check popup.js
node --check service_worker.js
python3 -m json.tool manifest.json > /dev/null
```

## Guidelines

- Keep `defaults.js` as the single source of truth for defaults, limits and presets.
- Keep **one** shared `AudioContext` per page; always dispose graphs and listeners for removed `<video>` elements.
- Debounce DOM/storage observers — YouTube's DOM mutates constantly.
- Update `popup.html` / `popup.js` together when adding a control, and keep `aria-label` on every slider.
- Bump `version` in `manifest.json` and update `CHANGELOG.md` for user-visible changes.
- Verify on a clean Chrome/Chromium profile via `chrome://extensions` → **Load unpacked**.

## Reporting bugs

Open a bug report with your Chrome/Chromium version, extension version, steps to reproduce, console errors from the YouTube page (`F12`), and whether any other audio extension is installed.
