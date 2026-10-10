// Boss identities and lair placement. Pure.
import { WASTES_RADIUS } from './terrain';

export const BOSS_IDS = ['brood_mother', 'queen'] as const;
export type BossId = (typeof BOSS_IDS)[number];

function seedAngle(seed: number): number {
  let h = Math.imul(seed ^ 0x9e3779b9, 0x85ebca6b);
  h = Math.imul(h ^ (h >>> 13), 0xc2b2ae35);
  return (((h ^ (h >>> 16)) >>> 0) / 4294967296) * Math.PI * 2;
}

/** Brood Mother nests in the plains; the hive sits deep in the wastes, roughly opposite. */
export function lairPosition(seed: number, boss: BossId): { x: number; z: number } {
  const base = seedAngle(seed);
  const [angle, dist] = boss === 'queen' ? [base, WASTES_RADIUS + 75] : [base + Math.PI * 0.75, 80];
  return { x: Math.cos(angle) * dist, z: Math.sin(angle) * dist };
}
