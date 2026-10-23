// Apex lifeforms (the bosses): identities, order, and where their territories lie. Pure.
import { biomeAt, inAcid, terrainHeight, type Biome } from './terrain';

export const BOSS_IDS = ['brood_mother', 'elder', 'leviathan', 'wyrm', 'queen'] as const;
export type BossId = (typeof BOSS_IDS)[number];

export interface BossInfo {
  name: string;
  biome: Biome;
  /** Lair distance from the crash site the search starts at. */
  radius: number;
}

export const BOSS_INFO: Record<BossId, BossInfo> = {
  brood_mother: { name: 'Brood Mother', biome: 'plains', radius: 85 },
  elder: { name: 'Mycelial Elder', biome: 'forest', radius: 180 },
  leviathan: { name: 'Bloated Leviathan', biome: 'marsh', radius: 275 },
  wyrm: { name: 'Frost Wyrm', biome: 'frost', radius: 250 },
  queen: { name: 'Hive Queen', biome: 'wastes', radius: 370 },
};

/** An Apex roams this far from the heart of its territory (its lair). */
export const APEX_TERRITORY = 35;
/** It shows itself when you come this close to its lair. */
export const APEX_WAKE = 45;

function seedAngle(seed: number): number {
  let h = Math.imul(seed ^ 0x9e3779b9, 0x85ebca6b);
  h = Math.imul(h ^ (h >>> 13), 0xc2b2ae35);
  return (((h ^ (h >>> 16)) >>> 0) / 4294967296) * Math.PI * 2;
}

const GOLDEN = Math.PI * (3 - Math.sqrt(5));

/**
 * Deterministic lair spot: walk a spiral of candidates from the boss's preferred angle and radius until
 * one sits in the right biome on dry ground. The wyrm takes the highest frost candidate it sees.
 */
export function lairPosition(seed: number, boss: BossId): { x: number; z: number } {
  const info = BOSS_INFO[boss];
  const base = seedAngle(seed) + BOSS_IDS.indexOf(boss) * 2.4;
  let best: { x: number; z: number; h: number } | null = null;
  for (let i = 0; i < 600; i++) {
    const a = base + i * GOLDEN;
    // Peaks can be anywhere outside the plains, so the wyrm searches the whole outer world.
    const r = boss === 'wyrm' ? 160 + ((i * 7) % 24) * 10 : info.radius + ((i % 9) - 4) * 9;
    const x = Math.cos(a) * r;
    const z = Math.sin(a) * r;
    const h = terrainHeight(seed, x, z);
    if (biomeAt(seed, x, z, h) !== info.biome || inAcid(seed, x, z, h)) continue;
    if (boss !== 'wyrm') return { x, z };
    if (!best || h > best.h) best = { x, z, h };
  }
  if (!best) throw new Error(`No ${info.biome} spot found for the ${info.name}'s lair with seed ${seed}`);
  return { x: best.x, z: best.z };
}
