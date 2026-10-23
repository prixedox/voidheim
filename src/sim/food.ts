// Valheim-style food: up to three distinct foods raise max health/stamina and add regen, fading as they digest.

// Each biome has a health, a stamina and a balanced dish, and each tier outclasses the last (Valheim's rule:
// the next biome's food is what lets you survive the next biome).
export const FOODS = {
  // Drift Plains
  glowberry: { health: 8, stamina: 20, regen: 0.5, duration: 240 },
  seared_protein: { health: 25, stamina: 8, regen: 1, duration: 360 },
  ration: { health: 30, stamina: 15, regen: 1.5, duration: 420 },
  charred_meat: { health: 5, stamina: 2, regen: 0, duration: 120 },
  sunroot: { health: 12, stamina: 12, regen: 0.5, duration: 240 },
  // Spore Forest
  stim_gel: { health: 10, stamina: 40, regen: 1, duration: 420 },
  bean_stew: { health: 40, stamina: 12, regen: 2, duration: 480 },
  fern_wrap: { health: 30, stamina: 30, regen: 2, duration: 480 },
  // Acid Marsh
  tuber_mash: { health: 45, stamina: 15, regen: 2, duration: 480 },
  spore_cake: { health: 20, stamina: 60, regen: 2, duration: 540 },
  marsh_stew: { health: 45, stamina: 35, regen: 3, duration: 540 },
  // Frost Peaks
  frost_jerky: { health: 40, stamina: 25, regen: 2, duration: 480 },
  pelt_hotpot: { health: 65, stamina: 20, regen: 3, duration: 600 },
  frostcap_soup: { health: 25, stamina: 75, regen: 3, duration: 600 },
  // Shard Wastes
  ember_chili: { health: 80, stamina: 25, regen: 4, duration: 660 },
  void_noodles: { health: 30, stamina: 90, regen: 4, duration: 660 },
  crystal_tart: { health: 70, stamina: 60, regen: 5, duration: 660 },
} as const;

export type FoodItem = keyof typeof FOODS;

export interface ActiveFood {
  item: FoodItem;
  /** Seconds of digestion left. */
  remaining: number;
}

export const MAX_FOODS = 3;
/** A food can be topped up once less than this fraction of it remains. */
const REFRESH_BELOW = 0.25;

export function isFood(item: string): item is FoodItem {
  return item in FOODS;
}

export function eat(foods: ActiveFood[], item: FoodItem): { ok: true; foods: ActiveFood[] } | { ok: false; reason: string } {
  const fresh: ActiveFood = { item, remaining: FOODS[item].duration };
  const existing = foods.find((f) => f.item === item);
  if (existing) {
    if (existing.remaining / FOODS[item].duration >= REFRESH_BELOW) return { ok: false, reason: 'You are not hungry for that yet.' };
    return { ok: true, foods: foods.map((f) => (f.item === item ? fresh : f)) };
  }
  if (foods.length >= MAX_FOODS) return { ok: false, reason: 'Stomach full. Wait for a meal to digest.' };
  return { ok: true, foods: [...foods, fresh] };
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
