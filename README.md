# Equalizer for YouTube

> Shape the sound of any YouTube video in real time — slowed + reverb, echo, bass and speed, without leaving the tab.

![Equalizer for YouTube banner](assets/banner.svg)

A small Manifest V3 extension for Chrome and Chromium. It taps the player's audio with the Web Audio API, lets you blend wet and dry signals, and syncs your settings across browsers. No build tools, no accounts, no network traffic.

[![Chrome / Chromium](https://img.shields.io/badge/browser-Chrome%20%7C%20Chromium-4285F4?logo=googlechrome&logoColor=white)](https://www.google.com/chrome/)
[![Manifest V3](https://img.shields.io/badge/manifest-V3-673AB7)](https://developer.chrome.com/docs/extensions/develop/migrate/what-is-mv3)
[![MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

---

## Quick start

1. `git clone https://github.com/mrx7014/Equlizer-Extention.git`
2. Visit `chrome://extensions` and switch on **Developer mode**.
3. Choose **Load unpacked** and select the cloned folder.
4. Play any YouTube video, then click the toolbar icon.

> [!NOTE]
> If you already had the extension loaded and pulled updates, press **Reload** on its card in `chrome://extensions` and refresh the YouTube tab.

---

## What you get

| Control | Range | What it does |
|---|---|---|
| **Speed** | `0.5x – 2.0x` | Native `playbackRate` — zero latency, pitch follows speed by default (authentic slowed / nightcore) |
| **Keep original pitch** | on/off | Enable to change tempo without pitch shift (podcast-style) |
| **Dry level** | `0 – 1.5` | Blend of the untouched original audio |
| **Bass** | `-12 – +20 dB` | Lowshelf boost/cut |
| **Frequency** | `40 – 300 Hz` | Center frequency of the bass shelf |
| **Tone** | `-12 – +6 dB` | High shelf at 6 kHz — cut for the warm, dark slowed+reverb sound |
| **Reverb** | mix / decay / damping | Convolution reverb with 25 ms pre-delay and energy-normalized impulse |
| **Echo** | mix / delay / feedback | Delay line with controlled feedback |

Fifteen ready-made presets: `Daily`, `Music`, `Mosque`, `Big`, `Hall`, `Cave`, `Slapback`, `Space`, `Bass Boost`, **`Slowed + Reverb`**, **`Deep Slowed`**, `Daycore`, `Nightcore`, `Lo-fi`, and `Reset`.

The `Slowed + Reverb` and `Deep Slowed` presets are tuned to the classic edited-track sound: speed drops with pitch (`0.75x` / `0.70x`, `preservesPitch = false`), a long dark reverb tail blooms after a 25 ms pre-delay, a gentle slapback adds space, bass gets weight and the highs are softened like tape. Every preset sets every control, so switching never leaves stale bass or speed behind.

**Keyboard shortcut:** `Ctrl + Shift + E` flips the effects on or off (remap it at `chrome://extensions/shortcuts`).

---

## Under the hood

```text
<video> ─► MediaElementSource ─┬─► Dry ────────────────────────────┐
                               ├─► Delay ⇄ Feedback ─► Echo Wet ────┼─► Volume ─► Bass ─► Limiter ─► Speakers
                               └─► Convolver (IR) ─► Reverb Wet ────┘
```

- **Speed uses native `playbackRate`** with `preservesPitch = false` by default, so slowing to `0.75x` also drops the pitch like a tape (no extra CPU). Tick **Keep original pitch** for pitch-preserved speed.
- **One `AudioContext` per page**, shared by every video and closed on `pagehide` — no context exhaustion while browsing.
- **One shared impulse response**, regenerated only when decay or damping changes; 25 ms pre-delay and energy normalization keep the tail lush and its volume stable across decay settings.
- **YouTube volume and mute stay wired** through a per-video gain node.
- **Master limiter** catches peaks when dry, reverb, echo and bass are stacked.
- **Reverb off = convolver bypassed** (`buffer = null`), so CPU stays low.
- Parameter changes are smoothed with `setTargetAtTime` to avoid clicks.

Works across YouTube's single-page navigation; hidden thumbnails and ad slots are ignored.

---

## Privacy & permissions

Only one permission is requested:

| Permission | Reason |
|---|---|
| `storage` | Persist slider positions and presets via `chrome.storage.sync` |

Host access is limited to `*.youtube.com` and `*.youtube-nocookie.com`. The extension performs **zero network requests**, collects no analytics, and never reads history or uploads audio.

---

## Troubleshooting

<details>
<summary>No audible difference after installing</summary>

Start a YouTube video and let it play once before opening the popup. Web Audio needs a user gesture to unlock the context. If it still stays quiet, click **Reload** in `chrome://extensions` and refresh YouTube.

</details>

<details>
<summary>Distorted or clipping audio</summary>

Hit **Reset** and raise one effect at a time. Keeping dry, reverb and echo mixes near `1.0` avoids harsh peaks; the built-in limiter helps but cannot fix extreme gain stacking.

</details>

<details>
<summary>Another audio extension is installed</summary>

Only one extension can call `createMediaElementSource()` on the same `<video>`. Disable ad-blocking audio tweaks, volume boosters or other equalizers, reload the page, and try again.

</details>

<details>
<summary>Speed resets to 1x on a new video or when using YouTube's speed menu</summary>

The extension re-applies your Speed on `play`, `ratechange`, and video changes. If YouTube's own speed menu overrides it, pick a preset again or move the Speed slider to re-apply.

</details>

<details>
<summary>High CPU usage or lag</summary>

Lower **Decay** to `2–3 s` or set reverb **Mix** to `0`. Long 8-second impulse responses are the heaviest setting on phones and low-power laptops.

</details>

<details>
<summary>Shortcut not responding</summary>

Check for a conflicting binding at `chrome://extensions/shortcuts`.

</details>

---

## Repository layout

```text
.
├── assets/
│   ├── banner.svg                 # This banner
│   └── icon16.png, icon48.png, icon128.png
├── defaults.js                    # Shared defaults, limits, presets
├── content.js                     # Web Audio graph injected into YouTube
├── popup.html / popup.js          # Popup UI and controls
├── service_worker.js              # Ctrl+Shift+E handler
├── manifest.json                  # Manifest V3
├── .github/workflows/ci.yml       # Syntax & integrity checks
├── CHANGELOG.md
├── CONTRIBUTING.md
└── LICENSE
```

## Development

No dependencies and no bundler. Before opening a PR, run:

```bash
node --check defaults.js && node --check content.js && node --check popup.js && node --check service_worker.js
python3 -m json.tool manifest.json > /dev/null
```

Keep `defaults.js` as the single source of truth for parameter ranges and presets. Add an `aria-label` whenever you add a slider. See [CONTRIBUTING.md](CONTRIBUTING.md) for details.

## Roadmap

- [ ] Multi-band (5/10-band) EQ alongside the bass shelf
- [ ] Export / import presets as JSON
- [ ] Optional support for other media sites
- [ ] Arabic / English localization via `chrome.i18n`

---

Copyright (c) 2026 MRX7014 · [MIT License](LICENSE)
