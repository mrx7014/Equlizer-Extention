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
