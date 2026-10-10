// Valheim-style food: up to two distinct foods raise max health/stamina, fading as they digest.

export const FOODS = {
  ration: { health: 25, stamina: 10, duration: 300 },
  stim_gel: { health: 5, stamina: 35, duration: 300 },
  spore_cake: { health: 45, stamina: 25, duration: 480 },
} as const;

export type FoodItem = keyof typeof FOODS;

export interface ActiveFood {
  item: FoodItem;
  /** Seconds of digestion left. */
  remaining: number;
}

export const MAX_FOODS = 2;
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

export function foodBonus(foods: ActiveFood[]): { health: number; stamina: number } {
  let health = 0;
  let stamina = 0;
  for (const f of foods) {
    const def = FOODS[f.item];
    const frac = Math.min(1, f.remaining / def.duration);
    health += def.health * frac;
    stamina += def.stamina * frac;
  }
  return { health, stamina };
}
