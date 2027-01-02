/* Equalizer Extension — popup controls */
(() => {
  'use strict';

  const sliderKeys = Object.keys(EQ_LIMITS);
  const UNITS = { bass: ' dB', bassFreq: ' Hz', tone: ' dB', reverbDecay: ' s', echoTime: ' s', speed: 'x' };
  const DECIMALS = { bass: 1, bassFreq: 0, tone: 1, reverbDecay: 1, echoTime: 2, speed: 2 };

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
      Boolean(preset.keepPitch) === Boolean(s.keepPitch) &&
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
    const keepPitch = document.getElementById('keepPitch');
    if (keepPitch) keepPitch.checked = current.keepPitch;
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

  const keepPitchInput = document.getElementById('keepPitch');
  if (keepPitchInput) {
    keepPitchInput.addEventListener('change', (event) => {
      current = eqSanitize({ ...current, keepPitch: event.target.checked });
      highlightPreset(matchingPreset(current));
      save({ keepPitch: event.target.checked });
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
