#!/usr/bin/env bash
# =====================================================================
#  Equalizer for YouTube v1.1.0 — One-Command Improvement Applier
#  Author: MRX7014 (https://github.com/mrx7014/Equlizer-Extention)
#
#  Usage: bash apply_equalizer_improvements.sh [PROJECT_DIR]
#  Creates a timestamped backup before overwriting or removing anything.
# =====================================================================
set -uo pipefail

TARGET="${1:-.}"
if [[ ! -f "$TARGET/manifest.json" ]]; then
  cur="$(pwd)"
  while [[ "$cur" != "/" && "$cur" != "." ]]; do
    [[ -f "$cur/manifest.json" ]] && { TARGET="$cur"; break; }
    cur="$(dirname "$cur")"
  done
fi
if [[ ! -f "$TARGET/manifest.json" ]]; then
  echo "Project root (manifest.json) not found. Run inside the repo or pass its path." >&2
  exit 1
fi
TARGET="$(cd "$TARGET" && pwd)"

BACKUP="$TARGET/.backup-equlizer-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP" || { echo "Cannot create backup dir" >&2; exit 1; }
echo "==> Target : $TARGET"
echo "==> Backup : $BACKUP"

for f in manifest.json defaults.js content.js popup.js popup.html service_worker.js \
         README.md CHANGELOG.md CONTRIBUTING.md LICENSE .gitignore .editorconfig \
         .github/workflows/ci.yml .github/workflows/release.yml \
         .github/ISSUE_TEMPLATE/bug_report.yml scripts/prepare_release.py \
         assets/banner.png assets/banner.jpg assets/banner.svg assets/logo.png \
         assets/icon16.png assets/icon48.png assets/icon128.png; do
  if [[ -f "$TARGET/$f" ]]; then
    mkdir -p "$BACKUP/$(dirname "$f")"
    cp -p "$TARGET/$f" "$BACKUP/$f"
  fi
done

# Remove oversized legacy images / unused banner.jpg
rm -f "$TARGET/assets/banner.png" "$TARGET/assets/logo.png" "$TARGET/assets/banner.jpg"

write_file() {
  mkdir -p "$TARGET/$(dirname "$1")"
  cat > "$TARGET/$1"
  echo "    + $1"
}

write_binary() {
  mkdir -p "$TARGET/$(dirname "$1")"
  printf '%s' "$2" | base64 -d > "$TARGET/$1"
  echo "    + $1 (binary)"
}

echo "==> Writing improved files:"
write_file 'manifest.json' <<'EQ_APPLY_EOF_0'
{
  "manifest_version": 3,
  "name": "Equalizer for YouTube",
  "short_name": "Equalizer",
  "version": "1.1.0",
  "description": "Real-time echo, reverb and bass controls for YouTube videos.",
  "minimum_chrome_version": "114",
  "author": "MRX7014",
  "homepage_url": "https://github.com/mrx7014/Equlizer-Extention",
  "permissions": ["storage"],
  "background": {
    "service_worker": "service_worker.js"
  },
  "action": {
    "default_popup": "popup.html",
    "default_title": "Equalizer for YouTube",
    "default_icon": {
      "16": "assets/icon16.png",
      "48": "assets/icon48.png",
      "128": "assets/icon128.png"
    }
  },
  "icons": {
    "16": "assets/icon16.png",
    "48": "assets/icon48.png",
    "128": "assets/icon128.png"
  },
  "commands": {
    "toggle-eq": {
      "suggested_key": { "default": "Ctrl+Shift+E" },
      "description": "Toggle audio effects on/off"
    }
  },
  "content_scripts": [
    {
      "matches": ["*://*.youtube.com/*", "*://*.youtube-nocookie.com/*"],
      "js": ["defaults.js", "content.js"],
      "run_at": "document_idle"
    }
  ]
}
EQ_APPLY_EOF_0

write_file 'defaults.js' <<'EQ_APPLY_EOF_1'
/* Shared defaults, limits and presets for Equalizer Extension (MV3) */
'use strict';

const EQ_DEFAULTS = Object.freeze({
  enabled: true,
  dry: 1.0,
  reverbMix: 0.35,
  reverbDecay: 2.5,
  reverbDamping: 0.5,
  echoMix: 0.35,
  echoTime: 0.3,
  echoFeedback: 0.4,
  bass: 0,
  bassFreq: 120
});

const EQ_LIMITS = Object.freeze({
  dry: [0, 1.5],
  reverbMix: [0, 1.2],
  reverbDecay: [0.3, 8],
  reverbDamping: [0, 1],
  echoMix: [0, 1.2],
  echoTime: [0.05, 1.5],
  echoFeedback: [0, 0.85],
  bass: [-12, 20],
  bassFreq: [40, 300]
});

function eqSanitize(raw) {
  const out = { ...EQ_DEFAULTS };
  if (!raw || typeof raw !== 'object') return out;
  out.enabled = typeof raw.enabled === 'boolean' ? raw.enabled : EQ_DEFAULTS.enabled;
  Object.keys(EQ_LIMITS).forEach((key) => {
    const value = Number(raw[key]);
    const [min, max] = EQ_LIMITS[key];
    out[key] = Number.isFinite(value) ? Math.min(max, Math.max(min, value)) : EQ_DEFAULTS[key];
  });
  return out;
}

function eqPreset(overrides) {
  return eqSanitize({ ...EQ_DEFAULTS, ...overrides });
}

/* Every preset is complete so switching never leaves stale bass/echo behind. */
const EQ_PRESETS = Object.freeze({
  daily:  eqPreset({ dry: 1.0, reverbMix: 0.2, reverbDecay: 1.5, reverbDamping: 0.5, echoMix: 0,    echoTime: 0.3,  echoFeedback: 0.2, bass: 3,  bassFreq: 120 }),
  music:  eqPreset({ dry: 1.0, reverbMix: 0.5, reverbDecay: 3.0, reverbDamping: 0.4, echoMix: 0.15, echoTime: 0.25, echoFeedback: 0.2, bass: 5,  bassFreq: 100 }),
  mosque: eqPreset({ dry: 1.0, reverbMix: 0.6, reverbDecay: 4.0, reverbDamping: 0.5, echoMix: 0.1,  echoTime: 0.35, echoFeedback: 0.2, bass: 0,  bassFreq: 120 }),
  big:    eqPreset({ dry: 0.9, reverbMix: 0.4, reverbDecay: 2.5, reverbDamping: 0.6, echoMix: 0.25, echoTime: 0.3,  echoFeedback: 0.4, bass: 8,  bassFreq: 80  }),
  hall:   eqPreset({ dry: 1.0, reverbMix: 0.7, reverbDecay: 3.5, reverbDamping: 0.4, echoMix: 0.1,  echoTime: 0.25, echoFeedback: 0.2, bass: 0,  bassFreq: 120 }),
  cave:   eqPreset({ dry: 1.0, reverbMix: 0.9, reverbDecay: 6.5, reverbDamping: 0.7, echoMix: 0.4,  echoTime: 0.6,  echoFeedback: 0.5, bass: 0,  bassFreq: 120 }),
  slap:   eqPreset({ dry: 1.0, reverbMix: 0.05,reverbDecay: 0.6, reverbDamping: 0.3, echoMix: 0.6,  echoTime: 0.12, echoFeedback: 0.25,bass: 0,  bassFreq: 120 }),
  space:  eqPreset({ dry: 1.0, reverbMix: 1.0, reverbDecay: 8.0, reverbDamping: 0.3, echoMix: 0.5,  echoTime: 0.75, echoFeedback: 0.7, bass: 0,  bassFreq: 120 }),
  bass:   eqPreset({ bass: 10, bassFreq: 100 }),
  reset:  eqSanitize(EQ_DEFAULTS)
});
EQ_APPLY_EOF_1

write_file 'content.js' <<'EQ_APPLY_EOF_2'
/* Equalizer Extension — Web Audio graph for YouTube (single shared AudioContext) */
(() => {
  'use strict';

  let settings = eqSanitize(EQ_DEFAULTS);
  let ctx = null;
  let masterBus = null; // lowshelf (bass) -> limiter -> destination
  let irBuffer = null;
  let irKey = '';
  let irTimer = null;
  let applyScheduled = false;

  const graphs = new WeakMap();     // video -> graph | { failed: true }
  const activeGraphs = new Set();   // iterable copy for shared IR updates

  function getContext() {
    if (ctx && ctx.state !== 'closed') return ctx;
    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    if (!AudioCtx) return null;

    ctx = new AudioCtx();
    const bass = ctx.createBiquadFilter();
    bass.type = 'lowshelf';

    // Prevent clipping when dry + reverb + echo + bass are all turned up.
    const limiter = ctx.createDynamicsCompressor();
    limiter.threshold.value = -6;
    limiter.knee.value = 6;
    limiter.ratio.value = 12;
    limiter.attack.value = 0.003;
    limiter.release.value = 0.15;

    bass.connect(limiter).connect(ctx.destination);
    masterBus = bass;
    return ctx;
  }

  function resume() {
    if (ctx && ctx.state === 'suspended') ctx.resume().catch(() => {});
  }
  // capture:true catches non-bubbling 'play' events from any <video>
  document.addEventListener('play', resume, true);
  document.addEventListener('pointerdown', resume, { once: true, passive: true });
  document.addEventListener('keydown', resume, { once: true });

  function makeImpulse(audioCtx, seconds, damping) {
    const rate = audioCtx.sampleRate;
    const length = Math.max(1, Math.floor(rate * Math.min(8, Math.max(0.3, seconds))));
    const buffer = audioCtx.createBuffer(2, length, rate);
    const lowPassAmount = 1 - damping * 0.9;
    for (let channel = 0; channel < 2; channel += 1) {
      const data = buffer.getChannelData(channel);
      let last = 0;
      for (let i = 0; i < length; i += 1) {
        const noise = Math.random() * 2 - 1;
        last += lowPassAmount * (noise - last);
        data[i] = last * Math.pow(1 - i / length, 3);
      }
    }
    return buffer;
  }

  function ensureIR(key, s) {
    if (!key || (irBuffer && irKey === key)) return;
    clearTimeout(irTimer);
    irTimer = setTimeout(() => {
      if (!ctx || ctx.state === 'closed') return;
      try {
        irBuffer = makeImpulse(ctx, s.reverbDecay, s.reverbDamping);
        irKey = key;
        activeGraphs.forEach((graph) => {
          if (graph.convolver.buffer !== irBuffer) graph.convolver.buffer = irBuffer;
        });
      } catch (err) {
        console.warn('[Equalizer] IR generation failed:', err);
      }
    }, 150);
  }

  function isTarget(video) {
    return video.isConnected &&
      video.getClientRects().length > 0 &&
      !video.closest('ytd-ad-slot, .ad-container, [data-ad]');
  }

  function buildGraph(video) {
    const audioCtx = getContext();
    if (!audioCtx) {
      graphs.set(video, { failed: true });
      return null;
    }
    try {
      const source = audioCtx.createMediaElementSource(video);
      const output = audioCtx.createGain();     // preserves YouTube volume & mute
      const dry = audioCtx.createGain();
      const delay = audioCtx.createDelay(2.0);
      const feedback = audioCtx.createGain();
      const echoWet = audioCtx.createGain();
      const convolver = audioCtx.createConvolver();
      const reverbWet = audioCtx.createGain();

      output.connect(masterBus);
      source.connect(dry).connect(output);
      source.connect(delay);
      delay.connect(feedback).connect(delay);
      delay.connect(echoWet).connect(output);
      source.connect(convolver);
      convolver.connect(reverbWet).connect(output);

      const graph = { source, output, dry, delay, feedback, echoWet, convolver, reverbWet, onVolume: null };
      graph.onVolume = () => {
        if (ctx && ctx.state !== 'closed') {
          graph.output.gain.setTargetAtTime(video.muted ? 0 : video.volume, ctx.currentTime, 0.02);
        }
      };
      video.addEventListener('volumechange', graph.onVolume);
      graph.onVolume();

      graphs.set(video, graph);
      activeGraphs.add(graph);
      return graph;
    } catch (err) {
      // e.g. another extension already called createMediaElementSource on this video
      console.warn('[Equalizer] Could not attach to video:', err);
      graphs.set(video, { failed: true });
      return null;
    }
  }

  function dispose(video) {
    const graph = graphs.get(video);
    if (!graph) return;
    if (!graph.failed) {
      if (graph.onVolume) video.removeEventListener('volumechange', graph.onVolume);
      activeGraphs.delete(graph);
      try { graph.source.disconnect(); } catch (_) {}
    }
    graphs.delete(video);
  }

  function apply(video, s) {
    let graph = graphs.get(video);
    if (graph && graph.failed) return;
    if (!graph) graph = buildGraph(video);
    if (!graph) return;

    const now = ctx.currentTime;
    const enabled = s.enabled;
    const smooth = (param, value) => param.setTargetAtTime(value, now, 0.03);

    smooth(graph.output.gain, video.muted ? 0 : video.volume);
    smooth(graph.dry.gain, enabled ? s.dry : 1);
    smooth(graph.echoWet.gain, enabled ? s.echoMix : 0);
    smooth(graph.reverbWet.gain, enabled ? s.reverbMix : 0);
    smooth(graph.delay.delayTime, s.echoTime);
    smooth(graph.feedback.gain, enabled ? s.echoFeedback : 0);
    smooth(masterBus.gain, enabled ? s.bass : 0);
    smooth(masterBus.frequency, s.bassFreq);

    // Null buffer => ConvolverNode skips expensive convolution when reverb is off.
    const activeReverb = enabled && s.reverbMix > 0;
    const key = activeReverb ? `${s.reverbDecay}|${s.reverbDamping}` : '';
    if (!activeReverb) {
      if (graph.convolver.buffer !== null) graph.convolver.buffer = null;
    } else if (irBuffer && irKey === key && graph.convolver.buffer !== irBuffer) {
      graph.convolver.buffer = irBuffer;
    }
  }

  function applyAll() {
    const s = eqSanitize(settings);
    const key = s.enabled && s.reverbMix > 0 ? `${s.reverbDecay}|${s.reverbDamping}` : '';
    if (key && ctx) ensureIR(key, s);
    document.querySelectorAll('video').forEach((video) => {
      if (!isTarget(video)) { dispose(video); return; }
      try { apply(video, s); } catch (err) { console.warn('[Equalizer]', err); }
    });
  }

  function scheduleApply() {
    if (applyScheduled) return;
    applyScheduled = true;
    setTimeout(() => { applyScheduled = false; applyAll(); }, 60);
  }

  chrome.storage.sync.get(EQ_DEFAULTS, (stored) => {
    settings = eqSanitize(stored);
    scheduleApply();
  });

  chrome.storage.onChanged.addListener((changes) => {
    Object.keys(changes).forEach((key) => { settings[key] = changes[key].newValue; });
    scheduleApply();
  });

  // React to SPA navigation and dynamic <video> nodes without hammering the DOM.
  const observer = new MutationObserver((mutations) => {
    let relevant = false;
    for (const m of mutations) {
      for (const node of m.removedNodes) {
        if (node.nodeName === 'VIDEO') dispose(node);
        else if (node.querySelectorAll) node.querySelectorAll('video').forEach(dispose);
      }
      for (const node of m.addedNodes) {
        if (node.nodeName === 'VIDEO' || (node.querySelectorAll && node.querySelector('video'))) {
          relevant = true;
          break;
        }
      }
      if (relevant) break;
    }
    if (relevant) scheduleApply();
  });
  observer.observe(document.documentElement, { childList: true, subtree: true });

  window.addEventListener('pagehide', () => {
    observer.disconnect();
    clearTimeout(irTimer);
    document.querySelectorAll('video').forEach(dispose);
    if (ctx && ctx.state !== 'closed') ctx.close().catch(() => {});
    ctx = null;
    irBuffer = null;
    irKey = '';
  });
})();
EQ_APPLY_EOF_2

write_file 'popup.js' <<'EQ_APPLY_EOF_3'
/* Equalizer Extension — popup controls */
(() => {
  'use strict';

  const sliderKeys = Object.keys(EQ_LIMITS);
  const UNITS = { bass: ' dB', bassFreq: ' Hz', reverbDecay: ' s', echoTime: ' s' };
  const DECIMALS = { bass: 1, bassFreq: 0, reverbDecay: 1, echoTime: 2 };

  let current = eqSanitize(EQ_DEFAULTS);
  let saveTimer = null;

  function setStatus(message, isError = false) {
    const el = document.getElementById('status');
    if (!el) return;
    el.textContent = message || '';
    el.className = message ? (isError ? 'status error' : 'status') : 'status';
  }

  function updateValue(key, value) {
    const el = document.getElementById(`${key}-value`);
    if (!el) return;
    const decimals = Object.prototype.hasOwnProperty.call(DECIMALS, key) ? DECIMALS[key] : 2;
    el.textContent = Number(value).toFixed(decimals) + (UNITS[key] || '');
  }

  function matchingPreset(s) {
    const found = Object.entries(EQ_PRESETS).find(([, preset]) =>
      sliderKeys.every((key) => Math.abs(Number(preset[key]) - Number(s[key])) < 0.001));
    return found ? found[0] : '';
  }

  function highlightPreset(name) {
    document.querySelectorAll('[data-preset]').forEach((button) => {
      const active = button.dataset.preset === name;
      button.classList.toggle('active', active);
      button.setAttribute('aria-pressed', String(active));
    });
  }

  function render(settings) {
    current = eqSanitize(settings);
    const enabled = document.getElementById('enabled');
    if (enabled) enabled.checked = current.enabled;
    sliderKeys.forEach((key) => {
      const input = document.getElementById(key);
      if (!input) return;
      input.value = current[key];
      updateValue(key, current[key]);
    });
    highlightPreset(matchingPreset(current));
  }

  function save(partial, debounce = false) {
    clearTimeout(saveTimer);
    const commit = () => {
      chrome.storage.sync.set(partial, () => {
        if (chrome.runtime.lastError) {
          setStatus(`Could not save settings: ${chrome.runtime.lastError.message}`, true);
        } else {
          setStatus('');
        }
      });
    };
    if (debounce) saveTimer = setTimeout(commit, 120);
    else commit();
  }

  chrome.storage.sync.get(EQ_DEFAULTS, (stored) => {
    if (chrome.runtime.lastError) {
      setStatus(`Could not load settings: ${chrome.runtime.lastError.message}`, true);
      render(EQ_DEFAULTS);
      return;
    }
    render(stored);
  });

  const enabledInput = document.getElementById('enabled');
  if (enabledInput) {
    enabledInput.addEventListener('change', (event) => {
      save({ enabled: event.target.checked });
    });
  }

  sliderKeys.forEach((key) => {
    const input = document.getElementById(key);
    if (!input) return;
    input.addEventListener('input', (event) => {
      const value = Number(event.target.value);
      updateValue(key, value);
      current = eqSanitize({ ...current, [key]: value });
      highlightPreset(matchingPreset(current));
      save({ [key]: value }, true); // debounce to respect storage.sync write limits
    });
  });

  document.querySelectorAll('[data-preset]').forEach((button) => {
    button.addEventListener('click', () => {
      const preset = EQ_PRESETS[button.dataset.preset];
      if (!preset) return;
      current = eqSanitize(preset);
      render(current);
      save(current);
    });
  });
})();
EQ_APPLY_EOF_3

write_file 'popup.html' <<'EQ_APPLY_EOF_4'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Equalizer for YouTube</title>
  <style>
    :root { color-scheme: dark; --accent: #8ab4ff; --border: #3a3a52; }
    * { box-sizing: border-box; }
    body {
      width: 340px; max-height: 620px; overflow-y: auto; margin: 0; padding: 14px;
      font-family: system-ui, sans-serif; background: #14141c; color: #eee;
    }
    h1 { font-size: 17px; margin: 0 0 3px; display: flex; justify-content: space-between; align-items: center; gap: 8px; }
    .subtitle { color: #8f98aa; font-size: 11px; margin-bottom: 12px; }
    h2 { font-size: 12px; color: var(--accent); margin: 14px 0 6px; letter-spacing: .4px; }
    .row { display: grid; grid-template-columns: 92px 1fr 58px; gap: 8px; align-items: center; margin: 6px 0; font-size: 13px; }
    .value { text-align: right; color: #aaa; font-variant-numeric: tabular-nums; direction: ltr; font-size: 11px; }
    input[type=range] { width: 100%; accent-color: var(--accent); }
    input[type=range]:focus-visible { outline: 2px solid var(--accent); outline-offset: 2px; }
    .presets { display: flex; gap: 6px; flex-wrap: wrap; margin-top: 12px; }
    button {
      background: #262636; color: #eee; border: 1px solid var(--border);
      border-radius: 8px; padding: 6px 9px; cursor: pointer; font-size: 12px;
    }
    button:hover, button:focus-visible { background: #32324a; outline: none; border-color: var(--accent); }
    button.active { background: #243352; border-color: var(--accent); color: #dbeafe; }
    .switch { font-size: 12px; display: flex; gap: 6px; align-items: center; color: #b9d0ff; cursor: pointer; }
    .hint, .status { color: #777f91; font-size: 11px; margin: 12px 0 0; line-height: 1.4; }
    .status.error { color: #ff8f8f; }
    kbd { background: #262636; border: 1px solid var(--border); border-radius: 4px; padding: 1px 4px; font-size: 10px; }
  </style>
</head>
<body>
  <h1>🎧 Equalizer for YouTube <label class="switch"><input type="checkbox" id="enabled"> On</label></h1>
  <div class="subtitle">Echo, reverb, and bass · <kbd>Ctrl+Shift+E</kbd> to toggle</div>

  <h2>Original Sound</h2>
  <div class="row"><span>Dry level</span><input type="range" id="dry" min="0" max="1.5" step="0.01" aria-label="Dry level"><span class="value" id="dry-value"></span></div>

  <h2>Bass</h2>
  <div class="row"><span>Bass</span><input type="range" id="bass" min="-12" max="20" step="0.5" aria-label="Bass boost in decibels"><span class="value" id="bass-value"></span></div>
  <div class="row"><span>Frequency</span><input type="range" id="bassFreq" min="40" max="300" step="5" aria-label="Bass frequency in hertz"><span class="value" id="bassFreq-value"></span></div>

  <h2>Reverb</h2>
  <div class="row"><span>Mix</span><input type="range" id="reverbMix" min="0" max="1.2" step="0.01" aria-label="Reverb mix"><span class="value" id="reverbMix-value"></span></div>
  <div class="row"><span>Decay</span><input type="range" id="reverbDecay" min="0.3" max="8" step="0.1" aria-label="Reverb decay in seconds"><span class="value" id="reverbDecay-value"></span></div>
  <div class="row"><span>Damping</span><input type="range" id="reverbDamping" min="0" max="1" step="0.01" aria-label="Reverb damping"><span class="value" id="reverbDamping-value"></span></div>

  <h2>Echo</h2>
  <div class="row"><span>Mix</span><input type="range" id="echoMix" min="0" max="1.2" step="0.01" aria-label="Echo mix"><span class="value" id="echoMix-value"></span></div>
  <div class="row"><span>Delay</span><input type="range" id="echoTime" min="0.05" max="1.5" step="0.01" aria-label="Echo delay in seconds"><span class="value" id="echoTime-value"></span></div>
  <div class="row"><span>Feedback</span><input type="range" id="echoFeedback" min="0" max="0.85" step="0.01" aria-label="Echo feedback"><span class="value" id="echoFeedback-value"></span></div>

  <div class="presets" role="group" aria-label="Presets">
    <button type="button" data-preset="daily" aria-pressed="false">Daily</button>
    <button type="button" data-preset="music" aria-pressed="false">Music</button>
    <button type="button" data-preset="mosque" aria-pressed="false">Mosque</button>
    <button type="button" data-preset="big" aria-pressed="false">Big</button>
    <button type="button" data-preset="hall" aria-pressed="false">Hall</button>
    <button type="button" data-preset="cave" aria-pressed="false">Cave</button>
    <button type="button" data-preset="slap" aria-pressed="false">Slapback</button>
    <button type="button" data-preset="space" aria-pressed="false">Space</button>
    <button type="button" data-preset="bass" aria-pressed="false">Bass Boost</button>
    <button type="button" data-preset="reset" aria-pressed="false">Reset</button>
  </div>
  <p class="status" id="status" role="status" aria-live="polite"></p>
  <p class="hint">Open and play a YouTube video once if you do not hear a difference. Volume and mute controls stay in sync.</p>
  <script src="defaults.js"></script>
  <script src="popup.js"></script>
</body>
</html>
EQ_APPLY_EOF_4

write_file 'service_worker.js' <<'EQ_APPLY_EOF_5'
/* Equalizer Extension — background service worker */
'use strict';

chrome.runtime.onInstalled.addListener(() => {
  chrome.storage.sync.get({ enabled: true }, (stored) => {
    if (typeof stored.enabled !== 'boolean') chrome.storage.sync.set({ enabled: true });
  });
});

chrome.commands.onCommand.addListener((command) => {
  if (command !== 'toggle-eq') return;
  chrome.storage.sync.get({ enabled: true }, (stored) => {
    chrome.storage.sync.set({ enabled: !stored.enabled });
  });
});
EQ_APPLY_EOF_5

write_file 'README.md' <<'EQ_APPLY_EOF_6'
# Equalizer for YouTube

> Shape the sound of any YouTube video in real time — echo, reverb and bass, without leaving the tab.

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
| **Dry level** | `0 – 1.5` | Blend of the untouched original audio |
| **Bass** | `-12 – +20 dB` | Lowshelf boost/cut |
| **Frequency** | `40 – 300 Hz` | Center frequency of the bass shelf |
| **Reverb** | mix / decay / damping | Convolution reverb from a generated impulse response |
| **Echo** | mix / delay / feedback | Delay line with controlled feedback |

Ten ready-made presets: `Daily`, `Music`, `Mosque`, `Big`, `Hall`, `Cave`, `Slapback`, `Space`, `Bass Boost`, and `Reset`. Every preset sets all sliders, so switching never leaves an old bass boost behind.

**Keyboard shortcut:** `Ctrl + Shift + E` flips the effects on or off (remap it at `chrome://extensions/shortcuts`).

---

## Under the hood

```text
<video> ─► MediaElementSource ─┬─► Dry ────────────────────────────┐
                               ├─► Delay ⇄ Feedback ─► Echo Wet ────┼─► Volume ─► Bass ─► Limiter ─► Speakers
                               └─► Convolver (IR) ─► Reverb Wet ────┘
```

- **One `AudioContext` per page**, shared by every video and closed on `pagehide` — no context exhaustion while browsing.
- **One shared impulse response**, regenerated only when decay or damping changes.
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
EQ_APPLY_EOF_6

write_file 'CHANGELOG.md' <<'EQ_APPLY_EOF_7'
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
EQ_APPLY_EOF_7

write_file 'CONTRIBUTING.md' <<'EQ_APPLY_EOF_8'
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
EQ_APPLY_EOF_8

write_file 'LICENSE' <<'EQ_APPLY_EOF_9'
MIT License

Copyright (c) 2026 MRX7014

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
EQ_APPLY_EOF_9

write_file '.gitignore' <<'EQ_APPLY_EOF_10'
.DS_Store
Thumbs.db
.vscode/
.idea/
*.zip
*.rar
*.log
node_modules/
.backup-equlizer-*/
EQ_APPLY_EOF_10

write_file '.editorconfig' <<'EQ_APPLY_EOF_11'
root = true

[*]
charset = utf-8
end_of_line = lf
insert_final_newline = true
trim_trailing_whitespace = true
indent_style = space
indent_size = 2

[*.md]
trim_trailing_whitespace = false
EQ_APPLY_EOF_11

write_file '.github/workflows/ci.yml' <<'EQ_APPLY_EOF_12'
name: CI

on:
  push:
    branches: [master]
  pull_request:

jobs:
  validate:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: JavaScript syntax
        run: |
          for f in defaults.js content.js popup.js service_worker.js; do
            node --check "$f"
          done

      - name: Manifest JSON validity
        run: python3 -m json.tool manifest.json > /dev/null

      - name: Check popup element IDs exist in HTML
        run: |
          python3 - <<'PY'
          import re, sys
          html = open("popup.html", encoding="utf-8").read()
          ids = set(re.findall(r'id="([^"]+)"', html))
          js = open("popup.js", encoding="utf-8").read()
          used = set(re.findall(r"getElementById\('([^']+)'\)", js))
          used |= {k + "-value" for k in re.findall(r"^  (\w+): \[", open("defaults.js", encoding="utf-8").read(), re.M)}
          missing = sorted(used - ids)
          if missing:
              print("Missing IDs in popup.html:", missing, file=sys.stderr)
              sys.exit(1)
          print(f"OK: {len(used)} popup IDs verified")
          PY

      - name: Check referenced assets exist
        run: |
          python3 - <<'PY'
          import json, pathlib, re, sys
          manifest = json.load(open("manifest.json", encoding="utf-8"))
          paths = set()
          for icon in manifest.get("icons", {}).values():
              paths.add(icon)
          for icon in manifest.get("action", {}).get("default_icon", {}).values():
              paths.add(icon)
          paths.update(manifest.get("content_scripts", [{}])[0].get("js", []))
          paths.add(manifest["action"]["default_popup"])
          paths.add(manifest["background"]["service_worker"])
          paths.update(re.findall(r'(?:src|href)="([^"]+\.(?:js|css|webp|png|svg))"', open("popup.html", encoding="utf-8").read()))
          paths.update(re.findall(r'!\[[^\]]*\]\(([^)]+\.(?:svg|png|jpg|webp))\)', open("README.md", encoding="utf-8").read()))
          for p in sorted(paths):
              if not pathlib.Path(p).is_file():
                  print("Missing asset:", p, file=sys.stderr)
                  sys.exit(1)
          print(f"OK: {len(paths)} referenced files exist")
          PY
EQ_APPLY_EOF_12

write_file '.github/workflows/release.yml' <<'EQ_APPLY_EOF_13'
name: Extension Build & Release

on:
  push:
    branches: [ main, master ]
    paths-ignore:
      - 'docs/**'
      - 'README.md'
    tags:
      - 'v*'
  pull_request:
    branches: [ main, master ]
  workflow_dispatch:
    inputs:
      publish_release:
        description: 'Publish a GitHub Release with the loadable extension ZIP and checksums'
        type: boolean
        default: true
      release_tag:
        description: 'Release version/tag (e.g. v1.2.0 or 1.2.0 — updates manifest.json & CHANGELOG.md before build)'
        type: string
        default: ''
      release_type:
        description: 'Release channel (stable / prerelease / draft)'
        type: choice
        options:
          - stable
          - prerelease
          - draft
        default: stable
      release_notes:
        description: 'Optional extra changelog items, one per line (blank = auto from commits)'
        type: string
        default: ''

permissions:
  contents: write

jobs:
  build:
    name: Validate, Package & Release Extension
    runs-on: ubuntu-latest

    steps:
      - name: Checkout repository
        uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - name: Validate sources
        run: |
          for f in defaults.js content.js popup.js service_worker.js; do
            node --check "$f"
          done
          python3 -m json.tool manifest.json > /dev/null
          echo "Syntax & manifest OK"

      - name: Sync release version, CHANGELOG.md & release notes
        id: meta
        env:
          RAW_VERSION_INPUT: ${{ inputs.release_tag }}
          RELEASE_NOTES_INPUT: ${{ inputs.release_notes }}
          RELEASE_TYPE_INPUT: ${{ inputs.release_type }}
          PUBLISH_RELEASE: ${{ inputs.publish_release }}
        run: |
          if [[ "${GITHUB_REF}" == refs/tags/v* ]]; then
            UPDATE_FLAG="--update-files"
          elif [[ "${GITHUB_EVENT_NAME}" == "workflow_dispatch" ]] && \
               [[ -n "${RAW_VERSION_INPUT}" || "${PUBLISH_RELEASE}" == "true" ]]; then
            UPDATE_FLAG="--update-files"
          else
            UPDATE_FLAG=""
          fi

          python3 scripts/prepare_release.py \
            --version "${RAW_VERSION_INPUT}" \
            --release-notes "${RELEASE_NOTES_INPUT}" \
            --release-type "${RELEASE_TYPE_INPUT:-stable}" \
            --notes-out release-notes.md \
            --github-output "$GITHUB_OUTPUT" \
            ${UPDATE_FLAG}

          echo "=== manifest.json version ==="
          python3 -c 'import json; print(json.load(open("manifest.json"))["version"])'
          echo "=== release-notes.md ==="
          cat release-notes.md

      - name: Package loadable extension ZIP & checksums
        env:
          TAG: ${{ steps.meta.outputs.tag }}
          ZIP: ${{ steps.meta.outputs.zip }}
        run: |
          mkdir -p dist
          STAGE="$RUNNER_TEMP/equalizer-unpacked"
          rm -rf "$STAGE"
          mkdir -p "$STAGE/assets"
          cp manifest.json defaults.js content.js popup.js popup.html service_worker.js "$STAGE/"
          cp assets/banner.svg assets/icon16.png assets/icon48.png assets/icon128.png "$STAGE/assets/"
          (cd "$STAGE" && python3 -m zipfile -c "$GITHUB_WORKSPACE/dist/$ZIP" \
            manifest.json defaults.js content.js popup.js popup.html service_worker.js \
            assets/banner.svg assets/icon16.png assets/icon48.png assets/icon128.png)
          test -s "dist/$ZIP" || { echo "ZIP archive was not created" >&2; exit 1; }
          (cd dist && sha256sum "$ZIP" > checksums.txt)
          ls -lh dist/

      - name: Upload ZIP as workflow artifact
        uses: actions/upload-artifact@v4
        with:
          name: equalizer-${{ steps.meta.outputs.tag }}
          path: dist/*
          if-no-files-found: error

      - name: Commit & push version bump and CHANGELOG.md
        if: github.event_name == 'workflow_dispatch' && inputs.publish_release && github.ref_type == 'branch'
        env:
          TAG: ${{ steps.meta.outputs.tag }}
          BRANCH: ${{ github.ref_name }}
        run: |
          git add manifest.json CHANGELOG.md
          if ! git diff --cached --quiet; then
            git config user.name "github-actions[bot]"
            git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
            git commit -m "chore(release): bump version to ${TAG} [skip ci]"
            git pull --rebase origin "${BRANCH}"
            git push origin "HEAD:${BRANCH}"
          else
            echo "No version metadata changes to commit."
          fi

      - name: Publish GitHub Release
        if: startsWith(github.ref, 'refs/tags/v') || (github.event_name == 'workflow_dispatch' && inputs.publish_release)
        env:
          GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}
          TAG: ${{ steps.meta.outputs.tag }}
          RELEASE_TYPE: ${{ steps.meta.outputs.release_type }}
        run: |
          FLAGS=(--title "Equalizer for YouTube $TAG" --notes-file release-notes.md)
          case "$RELEASE_TYPE" in
            prerelease) FLAGS+=(--prerelease) ;;
            draft)      FLAGS+=(--draft) ;;
            *)          FLAGS+=(--latest) ;;
          esac
          if gh release view "$TAG" >/dev/null 2>&1; then
            gh release edit "$TAG" "${FLAGS[@]}"
            gh release upload "$TAG" dist/* --clobber
          else
            gh release create "$TAG" dist/* --target "$(git rev-parse HEAD)" "${FLAGS[@]}"
          fi
EQ_APPLY_EOF_13

write_file '.github/ISSUE_TEMPLATE/bug_report.yml' <<'EQ_APPLY_EOF_14'
name: Bug report
description: Report an audio, UI or compatibility problem
title: "[Bug]: "
labels: ["bug"]
body:
  - type: textarea
    id: what
    attributes:
      label: What happened?
      description: Expected vs actual behaviour.
    validations:
      required: true

  - type: textarea
    id: steps
    attributes:
      label: Steps to reproduce
      value: |
        1. ...
        2. ...
        3. ...
    validations:
      required: true

  - type: textarea
    id: console
    attributes:
      label: Console errors
      description: Open DevTools (F12) on the YouTube tab and paste any `[Equalizer]` or red errors.
      render: shell

  - type: input
    id: browser
    attributes:
      label: Browser & version
      placeholder: "e.g. Chrome 131 on Windows 11"
    validations:
      required: true

  - type: input
    id: ext-version
    attributes:
      label: Extension version
      placeholder: "e.g. 1.1.0"
    validations:
      required: true

  - type: textarea
    id: other-ext
    attributes:
      label: Other audio extensions installed?
      description: List any ad blockers, volume boosters, or other Web Audio extensions.
EQ_APPLY_EOF_14

write_file 'scripts/prepare_release.py' <<'EQ_APPLY_EOF_15'
#!/usr/bin/env python3
"""Prepare version bump, CHANGELOG entry and release notes for Equalizer for YouTube."""
import argparse
import datetime
import json
import os
import re
import subprocess
import sys
from pathlib import Path

SEMVER = re.compile(r"^\d+\.\d+\.\d+$")


def git(*args):
    try:
        return subprocess.check_output(["git", *args], text=True, stderr=subprocess.DEVNULL).strip()
    except (subprocess.CalledProcessError, FileNotFoundError):
        return ""


def normalize_version(raw):
    clean = (raw or "").strip().lstrip("vV")
    return clean


def bump_changelog(changelog, version, items, date):
    text = changelog.read_text(encoding="utf-8") if changelog.exists() else "# Changelog\n"
    if f"## [{version}]" in text:
        return text
    bullets = "\n".join(f"- {item}" for item in items) or "- See the commit history for details."
    section = f"\n## [{version}] - {date}\n\n{bullets}\n"
    marker = "# Changelog\n"
    if text.startswith(marker):
        text = marker + section + text[len(marker):]
    else:
        text = "# Changelog\n" + section + text
    return text


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", default="")
    parser.add_argument("--release-notes", default="")
    parser.add_argument("--release-type", default="stable")
    parser.add_argument("--notes-out", default="release-notes.md")
    parser.add_argument("--github-output", default="")
    parser.add_argument("--update-files", action="store_true")
    args = parser.parse_args()

    ref = os.environ.get("GITHUB_REF", "")
    ref_name = os.environ.get("GITHUB_REF_NAME", "")
    repo = os.environ.get("GITHUB_REPOSITORY", "mrx7014/Equlizer-Extention")
    manifest_path = Path("manifest.json")
    changelog_path = Path("CHANGELOG.md")

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    current = manifest.get("version", "1.0.0")

    if ref.startswith("refs/tags/v"):
        clean = normalize_version(ref_name) or current
    else:
        clean = normalize_version(args.version) or current
    if not SEMVER.match(clean):
        sys.exit(f"Invalid semantic version: {clean!r} (expected X.Y.Z)")
    tag = f"v{clean}"

    extra = [line.strip("- ").strip() for line in args.release_notes.splitlines() if line.strip()]
    noise = ("chore(release):", "Delete apply_equalizer_improvements.sh", "Merge branch")

    def clean_items(lines):
        seen, result = set(), []
        for line in lines:
            item = line.strip().lstrip("- ").strip()
            if not item or line.lstrip().startswith("#") or line.strip() == "---" \
               or any(n in item for n in noise) or item in seen:
                continue
            seen.add(item)
            result.append(f"- {item}")
        return result

    def changelog_items():
        if not changelog_path.exists():
            return []
        text = changelog_path.read_text(encoding="utf-8")
        m = re.search(rf"^## \[{re.escape(clean)}\][^\n]*\n(.*?)(?=^## \[|\Z)", text, re.M | re.S)
        return clean_items(m.group(1).splitlines()) if m else []

    prev_tag = git("describe", "--tags", "--abbrev=0", f"{tag}^")
    commits = git("log", "--pretty=format:- %s", f"{prev_tag}..HEAD") if prev_tag else git("log", "-10", "--pretty=format:- %s")
    curated = changelog_items()
    items = clean_items(extra) + (curated or clean_items(commits.splitlines()))

    date = datetime.date.today().isoformat()
    if args.update_files:
        if clean != current:
            manifest["version"] = clean
            manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        changelog_path.write_text(bump_changelog(changelog_path, clean, items, date), encoding="utf-8")

    # Absolute tag URL so the banner renders in the GitHub Release body.
    banner = f"https://raw.githubusercontent.com/{repo}/{tag}/assets/banner.svg"
    zip_name = f"Equalizer-for-YouTube-{tag}.zip"
    notes = [
        f"![Equalizer for YouTube]({banner})",
        "",
        f"# Equalizer for YouTube {tag}",
        "",
        "Real-time echo, reverb and bass controls for YouTube — Manifest V3, no analytics.",
        "",
        "## What's new",
        "",
        *(items or ["- Maintenance update."]),
        "",
        "## Install",
        "",
        "1. Download and extract the ZIP asset below.",
        "2. Open `chrome://extensions`, enable **Developer mode**.",
        "3. Click **Load unpacked** and select the extracted folder.",
        "",
        "Verify the download with the included `checksums.txt` (`sha256sum -c checksums.txt`).",
        "",
        f"**Full changelog:** https://github.com/{repo}/commits/{tag}",
        "",
    ]
    Path(args.notes_out).write_text("\n".join(notes), encoding="utf-8")

    if args.github_output:
        with open(args.github_output, "a", encoding="utf-8") as out:
            out.write(f"tag={tag}\nversion={clean}\nrelease_type={args.release_type}\nzip={zip_name}\n")

    print(f"Version: {clean} | Tag: {tag} | Type: {args.release_type}")
    print(f"Notes written to {args.notes_out}")


if __name__ == "__main__":
    main()
EQ_APPLY_EOF_15

write_file 'assets/banner.svg' <<'EQ_APPLY_EOF_16'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 320" role="img" aria-label="Equalizer for YouTube — real-time echo, reverb and bass">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#080c1a"/>
      <stop offset="0.55" stop-color="#121a33"/>
      <stop offset="1" stop-color="#1b1033"/>
    </linearGradient>
    <linearGradient id="wave" x1="0" y1="1" x2="0" y2="0">
      <stop offset="0" stop-color="#00e5ff"/>
      <stop offset="0.5" stop-color="#5b8cff"/>
      <stop offset="1" stop-color="#e040fb"/>
    </linearGradient>
    <linearGradient id="title" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#ffffff"/>
      <stop offset="1" stop-color="#9ad8ff"/>
    </linearGradient>
    <radialGradient id="glow" cx="0.78" cy="0.5" r="0.45">
      <stop offset="0" stop-color="#5b8cff" stop-opacity="0.28"/>
      <stop offset="1" stop-color="#5b8cff" stop-opacity="0"/>
    </radialGradient>
  </defs>

  <rect width="1200" height="320" rx="16" fill="url(#bg)"/>
  <rect width="1200" height="320" rx="16" fill="url(#glow)"/>
  <rect x="1" y="1" width="1198" height="318" rx="15" fill="none" stroke="#2b3763" stroke-width="2"/>

  <!-- Sound rings on the right -->
  <g fill="none" stroke="#5b8cff" stroke-opacity="0.18" stroke-width="2">
    <circle cx="925" cy="160" r="70"/>
    <circle cx="925" cy="160" r="105"/>
    <circle cx="925" cy="160" r="140"/>
  </g>

  <!-- Equalizer bars -->
  <g fill="url(#wave)" opacity="0.95">
    <rect x="740" y="196" width="18" height="48" rx="9"/>
    <rect x="768" y="164" width="18" height="80" rx="9"/>
    <rect x="796" y="126" width="18" height="118" rx="9"/>
    <rect x="824" y="92"  width="18" height="152" rx="9"/>
    <rect x="852" y="140" width="18" height="104" rx="9"/>
    <rect x="880" y="60"  width="18" height="184" rx="9"/>
    <rect x="908" y="104" width="18" height="140" rx="9"/>
    <rect x="936" y="76"  width="18" height="168" rx="9"/>
    <rect x="964" y="132" width="18" height="112" rx="9"/>
    <rect x="992" y="170" width="18" height="74" rx="9"/>
    <rect x="1020" y="198" width="18" height="46" rx="9"/>
  </g>
  <line x1="720" y1="246" x2="1050" y2="246" stroke="#00e5ff" stroke-opacity="0.35" stroke-width="2"/>

  <!-- Title block -->
  <rect x="64" y="56" width="6" height="118" rx="3" fill="url(#wave)"/>
  <text x="92" y="126" font-family="Segoe UI, Inter, system-ui, sans-serif" font-size="68" font-weight="800" letter-spacing="2" fill="url(#title)">EQUALIZER</text>
  <text x="94" y="166" font-family="Segoe UI, Inter, system-ui, sans-serif" font-size="24" font-weight="600" fill="#9ad8ff">for YouTube</text>

  <text x="94" y="214" font-family="Segoe UI, Inter, system-ui, sans-serif" font-size="16" fill="#a4b2d4">Real-time Echo · Reverb · Bass Boost — right in your browser</text>

  <!-- Bottom metadata strip -->
  <line x1="64" y1="264" x2="1136" y2="264" stroke="#2b3763" stroke-width="1.5"/>
  <text x="64" y="290" font-family="Consolas, monospace" font-size="13" fill="#7d8cb5">Manifest V3  ·  Web Audio API  ·  Zero analytics  ·  Ctrl+Shift+E</text>
  <text x="1136" y="290" text-anchor="end" font-family="Segoe UI, Inter, system-ui, sans-serif" font-size="13" fill="#7d8cb5">by MRX7014</text>
</svg>
EQ_APPLY_EOF_16

write_binary 'assets/icon16.png' 'iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAMlSURBVDhPTZPtb1N1FMdr19t7y+1zR9shru2AbR0d9GG9XbfVjLm1NI4M60Pn05giDF5IImzKhmHFODbcGwMYo4QXhleEhEcTnS4zSHjQIAnqa/+Vj6e3m/jik9/v/n7nfHPO/X2PRfWk96ieXE3xZIRsTa3jaqC4MrLK+Tobd8++czWL4s4sa74Cqi9vonn7hDx2vYcmJYlNULQkqqvHPK+jrlPPs5hK3l5UT4+JXU9itWXwdh8g8uYiW945T2BkAT06jlXfhd2dXo/Nikjv/wUyKLqBGhwlfvZHcrf/ofPin4Rn7hI6eo/2yad09F9F8RRQ3JIs8apHBFRXSgSkZH8RtWWc+IW/iZ57ilr4Flt8AXvHHFr0I5yxWdLGKuXsmrS6F81fMtuQnygVbKlgD1RpPXKdrdMPado2iz06hbN7iuzVP9DbJ9CaK1h9FSrJFfbu/gZr8+toLa9KC6FyzdF5DFfiBJ3zj9G2f4jVUSQ4fob25VsMfv2EtqUbBF75hOcsSYKb3+b4yD080SNsip/A4thxsKZnTtNc/Ir4/BOaPCN4K5+SWl5hYGmNwWNrGIu/kFj8Ae++aWzOPB8M/0Y08QV69owIdBytOY3PCQxfIjJ1l9i+ZVKnH1E6+YDRyZvsf22V0sRNhmYekDz1kFh5kf3JVdriF3EZC9LC82M1vXsOV/oz/GO38ITK9BtXmCjd593h7zk09BPVoTtUi/fJZ7/DGXqZsfhtIpF5XF0nRUDcpW19Cy1UxT+6ghI7hMORord1jrGOy3yc/pVy+yVSL8zSJOZKhGc4vPNnHP43cLRUG8+o+frlSYbELO+zrfwYZ/gAlk0GDneB7cFJuRvE4nyJaHia+fRftDW/h03iVckzjaR5c6azFHFaIHYYo/CIxI7LtIRO4QseJ9J6ltLua8zkfqcrfFDEdpnx9bxnTnSLs9w92PQ4zs0jJHZ+STZzg77cHYr5a7zYvYTbv0eSuxqxdSf+Z2WxZD15A7tL5sEZlyfNYPf1YXWnsIiwIqvqbcyMiSlQn0bvgJRTn4cG2gZma4bsc+a9Zk6sxJj7OgP8C98fkrAR9xZTAAAAAElFTkSuQmCC'

write_binary 'assets/icon48.png' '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'

write_binary 'assets/icon128.png' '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'

echo "==> Verifying..."
if command -v node >/dev/null 2>&1; then
  for f in defaults.js content.js popup.js service_worker.js; do
    node --check "$TARGET/$f" || { echo "JS syntax FAILED: $f" >&2; exit 1; }
  done
  echo "    JS syntax OK"
fi
if command -v python3 >/dev/null 2>&1; then
  python3 -m json.tool "$TARGET/manifest.json" > /dev/null || { echo "Manifest JSON FAILED" >&2; exit 1; }
  echo "    manifest.json OK"
fi

cat <<EOF

✓ Done! Equalizer for YouTube v1.1.0 applied to: $TARGET
✓ Backups (including old 6 MB images) saved to: $BACKUP

Next steps:
  cd "$TARGET"
  # Reload the extension in chrome://extensions, then refresh YouTube
  git add -A
  git commit -m "feat: v1.1.0 — single AudioContext, limiter, volume sync, presets, a11y, CI and optimized assets"
  git push
EOF
