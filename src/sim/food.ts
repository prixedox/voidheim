// Meals: one at a time. A meal raises max health/stamina and adds regen, fading as it digests; the late
// ones last about twenty minutes. Eating at a table inside a pressurised habitat lifts Morale too.

// Each biome has a health, a stamina and a balanced dish, and each tier outclasses the last.
export const FOODS = {
  // Drift Plains
  glowberry: { health: 16, stamina: 40, regen: 0.5, duration: 480 },
  seared_protein: { health: 50, stamina: 16, regen: 1, duration: 720 },
  ration: { health: 60, stamina: 30, regen: 1.5, duration: 840 },
  charred_meat: { health: 10, stamina: 4, regen: 0, duration: 240 },
  sunroot: { health: 24, stamina: 24, regen: 0.5, duration: 480 },
  // Spore Forest
  stim_gel: { health: 20, stamina: 80, regen: 1, duration: 840 },
  bean_stew: { health: 80, stamina: 24, regen: 2, duration: 960 },
  fern_wrap: { health: 60, stamina: 60, regen: 2, duration: 960 },
  // Acid Marsh
  tuber_mash: { health: 90, stamina: 30, regen: 2, duration: 960 },
  spore_cake: { health: 40, stamina: 120, regen: 2, duration: 1080 },
  marsh_stew: { health: 90, stamina: 70, regen: 3, duration: 1080 },
  // Frost Peaks
  frost_jerky: { health: 80, stamina: 50, regen: 2, duration: 960 },
  pelt_hotpot: { health: 130, stamina: 40, regen: 3, duration: 1200 },
  frostcap_soup: { health: 50, stamina: 150, regen: 3, duration: 1200 },
  // Shard Wastes
  ember_chili: { health: 160, stamina: 50, regen: 4, duration: 1320 },
  void_noodles: { health: 60, stamina: 180, regen: 4, duration: 1320 },
  crystal_tart: { health: 140, stamina: 120, regen: 5, duration: 1320 },
} as const;

export type FoodItem = keyof typeof FOODS;

export interface ActiveFood {
  item: FoodItem;
  /** Seconds of digestion left. */
  remaining: number;
}

export const MAX_FOODS = 1;
/** A new meal replaces the current one once less than this fraction of it remains. */
const REFRESH_BELOW = 0.25;

export function isFood(item: string): item is FoodItem {
  return item in FOODS;
}

export function eat(foods: ActiveFood[], item: FoodItem): { ok: true; foods: ActiveFood[] } | { ok: false; reason: string } {
  const current = foods[0];
  if (current && current.remaining / FOODS[current.item].duration >= REFRESH_BELOW) return { ok: false, reason: 'Still digesting your last meal.' };
  return { ok: true, foods: [{ item, remaining: FOODS[item].duration }] };
}

export function stepFoods(foods: ActiveFood[], dt: number): ActiveFood[] {
  return foods.map((f) => ({ ...f, remaining: f.remaining - dt })).filter((f) => f.remaining > 0);
}

/** Max health/stamina bonus (fades linearly) and health regen per second (constant while digesting). */
export function foodBonus(foods: ActiveFood[]): { health: number; stamina: number; regen: number } {
  let health = 0;
  let stamina = 0;
  let regen = 0;
  for (const f of foods) {
    const def = FOODS[f.item];
    const frac = Math.min(1, f.remaining / def.duration);
    health += def.health * frac;
    stamina += def.stamina * frac;
    regen += def.regen;
  }
  return { health, stamina, regen };
}
