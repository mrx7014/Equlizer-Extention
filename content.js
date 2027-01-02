/* Equalizer Extension — Web Audio graph for YouTube (single shared AudioContext) */
(() => {
  'use strict';

  let settings = eqSanitize(EQ_DEFAULTS);
  let ctx = null;
  let masterBus = null; // lowshelf (bass) -> highshelf (tone) -> limiter -> destination
  let toneNode = null;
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

    // High shelf for the warm/dark tape tone of classic slowed + reverb edits.
    const tone = ctx.createBiquadFilter();
    tone.type = 'highshelf';
    tone.frequency.value = 6000;

    // Prevent clipping when dry + reverb + echo + bass are all turned up.
    const limiter = ctx.createDynamicsCompressor();
    limiter.threshold.value = -6;
    limiter.knee.value = 6;
    limiter.ratio.value = 12;
    limiter.attack.value = 0.003;
    limiter.release.value = 0.15;

    bass.connect(tone).connect(limiter).connect(ctx.destination);
    masterBus = bass;
    toneNode = tone;
    return ctx;
  }

  function resume() {
    if (ctx && ctx.state === 'suspended') ctx.resume().catch(() => {});
  }
  // capture:true catches non-bubbling 'play' / 'ratechange' events from any <video>
  document.addEventListener('play', () => { resume(); applySpeedAll(); }, true);
  document.addEventListener('ratechange', (event) => {
    const video = event.target;
    if (video && video.nodeName === 'VIDEO' && isTarget(video)) {
      try { enforceSpeed(video, eqSanitize(settings)); } catch (_) {}
    }
  }, true);
  document.addEventListener('pointerdown', resume, { once: true, passive: true });
  document.addEventListener('keydown', resume, { once: true });

  // Native playbackRate gives zero-latency slowed/nightcore with no extra CPU.
  // preservesPitch=false lets the pitch drop naturally with speed (tape feel).
  function enforceSpeed(video, s) {
    const active = s.enabled && Math.abs(s.speed - 1) > 0.001;
    const target = active ? s.speed : 1;
    const preserve = !active || s.keepPitch;
    if ('preservesPitch' in video && video.preservesPitch !== preserve) video.preservesPitch = preserve;
    if ('webkitPreservesPitch' in video && video.webkitPreservesPitch !== preserve) video.webkitPreservesPitch = preserve;
    if (Math.abs(video.playbackRate - target) > 0.001) video.playbackRate = target;
  }

  function applySpeedAll() {
    const s = eqSanitize(settings);
    document.querySelectorAll('video').forEach((video) => {
      if (!isTarget(video)) return;
      try { enforceSpeed(video, s); } catch (_) {}
    });
  }

  function makeImpulse(audioCtx, seconds, damping) {
    const rate = audioCtx.sampleRate;
    const preDelay = Math.floor(rate * 0.025); // 25 ms: dry stays upfront, tail blooms after
    const length = Math.max(1, Math.floor(rate * Math.min(8, Math.max(0.3, seconds))));
    const buffer = audioCtx.createBuffer(2, preDelay + length, rate);
    const lowPassAmount = 1 - damping * 0.9;
    let energy = 0;

    for (let channel = 0; channel < 2; channel += 1) {
      const data = buffer.getChannelData(channel);
      let last = 0;
      for (let i = 0; i < length; i += 1) {
        const noise = Math.random() * 2 - 1;
        last += lowPassAmount * (noise - last);
        const sample = last * Math.pow(1 - i / length, 2.5); // smooth, long tail
        data[preDelay + i] = sample;
        energy += sample * sample;
      }
    }

    // Normalize total energy so changing Decay doesn't jump the reverb volume.
    const norm = 0.55 / (Math.sqrt(energy) || 1);
    for (let channel = 0; channel < 2; channel += 1) {
      const data = buffer.getChannelData(channel);
      for (let i = preDelay; i < data.length; i += 1) data[i] *= norm;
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
      convolver.normalize = false; // we normalize the IR ourselves for stable level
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
    if (toneNode) smooth(toneNode.gain, enabled ? s.tone : 0);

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
      try { enforceSpeed(video, s); } catch (err) { console.warn('[Equalizer speed]', err); }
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
