<div align="center">

![Equalizer for YouTube](assets/banner.jpg)

**Real-time echo, reverb and bass controls for YouTube — right in your browser.**

[![Manifest](https://img.shields.io/badge/Manifest-V3-673ab7?style=flat-square)](https://developer.chrome.com/docs/extensions/develop/migrate/what-is-mv3)
[![Platform](https://img.shields.io/badge/Platform-Chrome%20%2F%20Chromium-4285f4?style=flat-square&logo=googlechrome&logoColor=white)](https://www.google.com/chrome/)
[![License](https://img.shields.io/badge/License-MIT-blue?style=flat-square)](LICENSE)
[![Version](https://img.shields.io/badge/Version-1.1.0-2ea043?style=flat-square)](CHANGELOG.md)
[![Author](https://img.shields.io/badge/by-MRX7014-ff6b6b?style=flat-square)](https://github.com/mrx7014)

</div>

---

## ✦ What is Equalizer for YouTube?

A lightweight, privacy-friendly Chrome/Chromium extension that taps into YouTube's `<video>` element with the **Web Audio API** and lets you blend dry audio, echo, reverb and bass boost in real time — no accounts, no external servers, no build step.

> Tune the sound of any YouTube video in one click.

---

## ✦ Features

- **Single shared AudioContext** — no audio-context leak across YouTube's single-page navigation
- **Real-time effects** — dry level, bass boost with adjustable frequency, convolution reverb (mix / decay / damping), echo (mix / delay / feedback)
- **Master limiter** — protects against clipping when effects are stacked
- **Volume & mute stay in sync** with YouTube's own player controls
- **10 complete presets** — Daily, Music, Mosque, Big, Hall, Cave, Slapback, Space, Bass Boost, Reset
- **Keyboard shortcut** — `Ctrl+Shift+E` toggles effects instantly
- **Accessible popup** — labelled sliders, units, active-preset highlight, storage error messages
- **Settings synced** via `chrome.storage.sync`
- **No analytics, no network requests, no data collection**

---

## ✦ Installation

1. Download or clone this repository:
   ```bash
   git clone https://github.com/mrx7014/Equlizer-Extention.git
   ```
2. Open `chrome://extensions` in Chrome/Chromium (or `edge://extensions` in Edge).
3. Enable **Developer mode**.
4. Click **Load unpacked** and select the project folder.
5. After updating the files, click **Reload** on the extension card.
6. Open a YouTube video, press **Play**, then click the extension icon.

---

## ✦ Usage

```text
Click the toolbar icon  → adjust sliders or pick a preset
Ctrl + Shift + E        → toggle effects on/off
```

YouTube is a single-page app: switching videos works automatically without reloading the extension.

---

## ✦ How it works

```text
YouTube <video>
   └─ MediaElementAudioSourceNode
        ├─ Dry ─────────────────────────┐
        ├─ Delay ⇄ Feedback → Echo Wet ─┼→ Volume Gain → Lowshelf (Bass) → Limiter → Speakers
        └─ Convolver (IR) → Reverb Wet ─┘
```

- One `AudioContext` is shared for the whole page and closed on `pagehide`.
- One shared impulse-response buffer is generated and reused for all videos.
- When reverb is off, the convolver buffer is set to `null` to skip expensive processing.
- Parameters are automated with `setTargetAtTime` to avoid clicks.

---

## ✦ Permissions & Privacy

| Permission | Why |
|---|---|
| `storage` | Save your slider values and active preset with `chrome.storage.sync` |

The extension only runs on `*.youtube.com` and `*.youtube-nocookie.com`. It makes **no network requests**, reads no browsing history, and never transmits audio or settings anywhere.

---

## ✦ Troubleshooting

| Problem | Fix |
|---|---|
| No difference in sound | Play a YouTube video once after installing, then open the popup and toggle **On** off/on |
| Still silent after an update | Go to `chrome://extensions` and click **Reload** on the extension card, then refresh YouTube |
| Effects stop after many videos | Fixed in v1.1.0 (single shared AudioContext); make sure you are on v1.1.0+ |
| YouTube volume/mute not working | Fixed in v1.1.0; reload the extension if using an older version |
| No sound at all / distorted | Try **Reset**, lower dry/reverb/echo mixes, or disable other audio extensions that tap YouTube |
| High CPU / lag | Reduce Reverb **Decay** (2–3 s) or turn **Off** reverb; ads and hidden thumbnails are skipped |
| Shortcut does nothing | Check `chrome://extensions/shortcuts` for `Ctrl+Shift+E` conflicts |

---

## ✦ Project structure

```text
.
├── assets/
│   ├── banner.jpg      # README banner (52 KB)
│   └── icon16.png, icon48.png, icon128.png
├── defaults.js         # Shared defaults, limits & presets
├── manifest.json       # Manifest V3 configuration
├── content.js          # Web Audio graph on YouTube
├── popup.html          # Popup UI
├── popup.js            # Popup controls
├── service_worker.js   # Keyboard shortcut handler
├── CHANGELOG.md
├── CONTRIBUTING.md
└── README.md
```

---

## ✦ Development

No build step or dependencies required. Validate before committing:

```bash
node --check content.js
node --check popup.js
node --check defaults.js
node --check service_worker.js
python3 -m json.tool manifest.json > /dev/null
```

To package a store/distribution ZIP, include only runtime files (`manifest.json`, `*.js`, `popup.html`, `assets/`) — exclude `.git`, `.github` and docs.

---

## ✦ Roadmap

- [ ] Multi-band (5/10-band) equalizer in addition to bass shelf
- [ ] Export / import presets as JSON
- [ ] Optional support for other audio/video sites
- [ ] Arabic / English localization via `chrome.i18n`

---

## ✦ License

[MIT License](LICENSE) — Copyright (c) 2026 MRX7014.

---

<div align="center">

Made with ❤️ by **MRX7014** · *If this helped, drop a ⭐!*

</div>
