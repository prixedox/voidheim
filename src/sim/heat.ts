// Energy weapons heat up instead of using ammo. Past the limit they overheat and must vent down before they
// fire again. Pure.

export const HEAT_MAX = 100;
/** Degrees shed per second while not firing. */
export const COOL_RATE = 30;
/** An overheated weapon fires again once it has vented down to this. */
export const VENT_DONE = 35;

export interface Heat {
  value: number;
  venting: boolean;
}

export function coldHeat(): Heat {
  return { value: 0, venting: false };
}

/** Add one shot's heat; null if it's venting and can't fire. Hitting the limit starts a vent. */
export function fireHeat(h: Heat, heat: number): Heat | null {
  if (h.venting) return null;
  const value = Math.min(HEAT_MAX, h.value + heat);
  return { value, venting: value >= HEAT_MAX };
}

export function coolHeat(h: Heat, dt: number): Heat {
  if (h.value === 0) return h;
  const value = Math.max(0, h.value - COOL_RATE * dt);
  return { value, venting: h.venting && value > VENT_DONE };
}
