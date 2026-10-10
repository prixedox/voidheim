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
}

export const BASE_O2 = 100;
const O2_DRAIN = 0.9;
const O2_SPRINT_MULT = 1.8;
const O2_REFILL = 25;
const SUFFOCATION_DPS = 5;
const SHELTER_REGEN = 3;
const STAMINA_SPRINT_DRAIN = 14;
const STAMINA_REGEN = 18;

export function newVitals(maxOxygen: number): Vitals {
  return { health: 100, maxHealth: 100, stamina: 100, maxStamina: 100, oxygen: maxOxygen, maxOxygen };
}

const clamp = (v: number, max: number) => Math.min(max, Math.max(0, v));

export function stepVitals(v: Vitals, input: VitalsInput): Vitals {
  const { dt, breathable, sprinting } = input;
  const oxygen = breathable
    ? clamp(v.oxygen + O2_REFILL * dt, v.maxOxygen)
    : clamp(v.oxygen - O2_DRAIN * (sprinting ? O2_SPRINT_MULT : 1) * dt, v.maxOxygen);
  let health = v.health;
  if (oxygen <= 0) health -= SUFFOCATION_DPS * dt;
  else if (breathable) health += SHELTER_REGEN * dt;
  const stamina = sprinting ? v.stamina - STAMINA_SPRINT_DRAIN * dt : v.stamina + STAMINA_REGEN * dt;
  return { ...v, oxygen, health: clamp(health, v.maxHealth), stamina: clamp(stamina, v.maxStamina) };
}

/** Returns new vitals, or null if there is not enough stamina. */
export function spendStamina(v: Vitals, cost: number): Vitals | null {
  return v.stamina >= cost ? { ...v, stamina: v.stamina - cost } : null;
}
