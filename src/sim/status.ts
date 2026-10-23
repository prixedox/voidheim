// Status effects: timed buffs/debuffs plus conditions derived from the environment each frame. Pure.

export type TimedStatus = 'morale' | 'poisoned' | 'wet' | 'antitox' | 'vigor' | 'frost_ward' | 'unburdened';
export type DerivedStatus = 'pressurised' | 'cold' | 'freezing' | 'encumbered' | 'void' | 'irradiated';
export type StatusId = TimedStatus | DerivedStatus;

export const STATUS_INFO: Record<StatusId, { name: string; icon: string; good: boolean; text: string }> = {
  morale: { name: 'Morale', icon: '☾', good: true, text: 'Stamina regen +50 %, skills learn 50 % faster.' },
  pressurised: { name: 'Pressurised', icon: '⌂', good: true, text: 'Inside a sealed habitat with running life support: free air and warmth. Stay to lift your Morale.' },
  antitox: { name: 'Antitox', icon: '✚', good: true, text: 'Immune to poison.' },
  vigor: { name: 'Vigor', icon: '⚡', good: true, text: 'Stamina regen +60 %.' },
  frost_ward: { name: 'Frost Ward', icon: '❄', good: true, text: 'Warm without a cloak or heater: no Cold, no Freezing.' },
  unburdened: { name: 'Unburdened', icon: '⚖', good: true, text: 'Carry weight +150.' },
  poisoned: { name: 'Poisoned', icon: '☣', good: false, text: 'Losing health.' },
  wet: { name: 'Wet', icon: '☂', good: false, text: 'Stamina regen −25 %.' },
  cold: { name: 'Cold', icon: '❄', good: false, text: 'No health regen, stamina regen −40 %. Wear a Thermal Cloak, stand by a powered heater, or get inside a habitat.' },
  freezing: { name: 'Freezing', icon: '❆', good: false, text: 'Losing health. Wear a Thermal Cloak, stand by a powered heater, or get inside a habitat.' },
  encumbered: { name: 'Encumbered', icon: '⚖', good: false, text: 'Carrying too much: can\'t sprint, slow, stamina drains.' },
  irradiated: { name: 'Irradiated', icon: '☢', good: false, text: 'A solar flare: losing health. Get inside a shielded habitat or underground.' },
  void: { name: 'Void Storm', icon: '✸', good: false, text: 'The storm tears at you. Turn back!' },
};

export type Timed = Partial<Record<TimedStatus, number>>;

export const POISON_DPS = 3;
export const FREEZING_DPS = 2;
export const VOID_DPS = 12;
export const FLARE_DPS = 4;
export const WET_LINGER = 60;
/** Seconds inside a pressurised habitat before Morale lifts. */
export const MORALE_DELAY = 20;
export const MORALE_BASE = 480;
export const MORALE_PER_COMFORT = 60;

export function moraleDuration(comfort: number): number {
  return MORALE_BASE + MORALE_PER_COMFORT * comfort;
}

export function stepTimed(t: Timed, dt: number): Timed {
  const out: Timed = {};
  for (const [k, v] of Object.entries(t) as [TimedStatus, number][]) if (v - dt > 0) out[k] = v - dt;
  return out;
}

/** Add (or extend to at least) `seconds` of a status. Antitox blocks poison. */
export function applyTimed(t: Timed, id: TimedStatus, seconds: number): Timed {
  if (id === 'poisoned' && (t.antitox ?? 0) > 0) return t;
  return { ...t, [id]: Math.max(t[id] ?? 0, seconds) };
}

export interface Environment {
  /** Frost biome; nights in the frost are deadly, days just cold. */
  frost: boolean;
  night: boolean;
  blizzard: boolean;
  /** Thermal cloak worn, a powered heater within reach, or inside a habitat. */
  warm: boolean;
  pressurised: boolean;
  encumbered: boolean;
  inVoid: boolean;
  /** Out in a solar flare, unshielded. */
  irradiated: boolean;
}

export function derived(env: Environment): DerivedStatus[] {
  const out: DerivedStatus[] = [];
  if (env.pressurised) out.push('pressurised');
  if (env.frost && !env.warm) out.push(env.night || env.blizzard ? 'freezing' : 'cold');
  if (env.encumbered) out.push('encumbered');
  if (env.inVoid) out.push('void');
  if (env.irradiated) out.push('irradiated');
  return out;
}

export interface StatusEffects {
  staminaRegenMult: number;
  healthRegenAllowed: boolean;
  dps: number;
  xpMult: number;
}

export function effects(timed: Timed, active: DerivedStatus[]): StatusEffects {
  let staminaRegenMult = 1;
  let dps = 0;
  let healthRegenAllowed = true;
  if ((timed.morale ?? 0) > 0) staminaRegenMult *= 1.5;
  if ((timed.vigor ?? 0) > 0) staminaRegenMult *= 1.6;
  if ((timed.wet ?? 0) > 0) staminaRegenMult *= 0.75;
  if ((timed.poisoned ?? 0) > 0) {
    dps += POISON_DPS;
    healthRegenAllowed = false;
  }
  if (active.includes('cold') || active.includes('freezing')) {
    staminaRegenMult *= 0.6;
    healthRegenAllowed = false;
  }
  if (active.includes('freezing')) dps += FREEZING_DPS;
  if (active.includes('void')) dps += VOID_DPS;
  if (active.includes('irradiated')) dps += FLARE_DPS;
  return { staminaRegenMult, healthRegenAllowed, dps, xpMult: (timed.morale ?? 0) > 0 ? 1.5 : 1 };
}
