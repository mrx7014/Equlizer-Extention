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
  bassFreq: 120,
  tone: 0,
  speed: 1.0,
  keepPitch: false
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
  bassFreq: [40, 300],
  tone: [-12, 6],
  speed: [0.5, 2.0]
});

function eqSanitize(raw) {
  const out = { ...EQ_DEFAULTS };
  if (!raw || typeof raw !== 'object') return out;
  out.enabled = typeof raw.enabled === 'boolean' ? raw.enabled : EQ_DEFAULTS.enabled;
  out.keepPitch = typeof raw.keepPitch === 'boolean' ? raw.keepPitch : EQ_DEFAULTS.keepPitch;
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
  // Slowed + Reverb character: pitch drops with speed, long dark tail,
  // gentle slapback, warm low end and softened highs (tape-like).
  slowed:    eqPreset({ speed: 0.75, keepPitch: false, dry: 0.9,  reverbMix: 0.75, reverbDecay: 5.0, reverbDamping: 0.7,  echoMix: 0.12, echoTime: 0.35, echoFeedback: 0.2,  bass: 6, bassFreq: 95,  tone: -4 }),
  deepslow:  eqPreset({ speed: 0.70, keepPitch: false, dry: 0.85, reverbMix: 0.9,  reverbDecay: 6.5, reverbDamping: 0.8,  echoMix: 0.18, echoTime: 0.45, echoFeedback: 0.25, bass: 8, bassFreq: 85,  tone: -6 }),
  daycore:   eqPreset({ speed: 0.85, keepPitch: false, dry: 0.95, reverbMix: 0.55, reverbDecay: 3.5, reverbDamping: 0.65, echoMix: 0.05, echoTime: 0.30, echoFeedback: 0.15, bass: 4, bassFreq: 105, tone: -2 }),
  nightcore: eqPreset({ speed: 1.25, keepPitch: false, dry: 1.0,  reverbMix: 0.15, reverbDecay: 1.2, reverbDamping: 0.4,  echoMix: 0,    echoTime: 0.25, echoFeedback: 0.2,  bass: 2, bassFreq: 120, tone: 2 }),
  lofi:      eqPreset({ speed: 0.92, keepPitch: false, dry: 0.95, reverbMix: 0.45, reverbDecay: 2.5, reverbDamping: 0.8,  echoMix: 0.1,  echoTime: 0.30, echoFeedback: 0.2,  bass: 5, bassFreq: 100, tone: -5 }),
  reset:  eqSanitize(EQ_DEFAULTS)
});
