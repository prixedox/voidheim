// Health / stamina / oxygen rules. Pure.

export interface Vitals {
  health: number;
  maxHealth: number;
  stamina: number;
  maxStamina: number;
  oxygen: number;
  maxOxygen: number;
}

export interface VitalsInput {
  dt: number;
  /** Inside an O2 generator bubble. */
  breathable: boolean;
  sprinting: boolean;
  /** Extra health per second (food, shelter); applied only if regen is allowed. */
  healthRegen: number;
  healthRegenAllowed: boolean;
  staminaRegenMult: number;
  /** Multiplier on sprint stamina drain (Running skill). */
  sprintDrainMult: number;
  /** Damage per second from the environment and statuses. */
  dps: number;
  /** Carrying too much: stamina drains slowly even at rest. */
  encumbered: boolean;
  /** Multiplier on oxygen drain (held ground thins the poison). */
  o2DrainMult: number;
}

export const BASE_O2 = 100;
const O2_DRAIN = 0.9;
const O2_SPRINT_MULT = 1.8;
const O2_REFILL = 25;
const SUFFOCATION_DPS = 5;
const SHELTER_REGEN = 3;
const STAMINA_SPRINT_DRAIN = 14;
const STAMINA_REGEN = 18;
const ENCUMBERED_DRAIN = 6;

export function newVitals(maxOxygen: number): Vitals {
  return { health: 100, maxHealth: 100, stamina: 100, maxStamina: 100, oxygen: maxOxygen, maxOxygen };
}

/** Inputs for a quiet step with no buffs or hazards (tests, menus). */
export function calmInput(dt: number, breathable: boolean, sprinting: boolean): VitalsInput {
  return { dt, breathable, sprinting, healthRegen: 0, healthRegenAllowed: true, staminaRegenMult: 1, sprintDrainMult: 1, dps: 0, encumbered: false, o2DrainMult: 1 };
}

const clamp = (v: number, max: number) => Math.min(max, Math.max(0, v));

export function stepVitals(v: Vitals, input: VitalsInput): Vitals {
  const { dt, breathable, sprinting } = input;
  const oxygen = breathable
    ? clamp(v.oxygen + O2_REFILL * dt, v.maxOxygen)
    : clamp(v.oxygen - O2_DRAIN * (sprinting ? O2_SPRINT_MULT : 1) * input.o2DrainMult * dt, v.maxOxygen);
  let health = v.health - input.dps * dt;
  if (oxygen <= 0) health -= SUFFOCATION_DPS * dt;
  else if (input.healthRegenAllowed) health += (input.healthRegen + (breathable ? SHELTER_REGEN : 0)) * dt;
  let stamina: number;
  if (sprinting) stamina = v.stamina - STAMINA_SPRINT_DRAIN * input.sprintDrainMult * dt;
  else if (input.encumbered) stamina = v.stamina - ENCUMBERED_DRAIN * dt;
  else stamina = v.stamina + STAMINA_REGEN * input.staminaRegenMult * dt;
  return { ...v, oxygen, health: clamp(health, v.maxHealth), stamina: clamp(stamina, v.maxStamina) };
}

/** Returns new vitals, or null if there is not enough stamina. */
export function spendStamina(v: Vitals, cost: number): Vitals | null {
  return v.stamina >= cost ? { ...v, stamina: v.stamina - cost } : null;
}
