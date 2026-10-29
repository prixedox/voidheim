// Apex lifeforms (the bosses): identities, order, and where their territories lie. Pure.
import { biomeAt, CLASSIC_RADIUS, inAcid, terrainHeight, worldRadius, type Biome } from './terrain';

export const BOSS_IDS = ['brood_mother', 'elder', 'leviathan', 'wyrm', 'queen'] as const;
export type BossId = (typeof BOSS_IDS)[number];

export interface BossInfo {
  name: string;
  biome: Biome;
  /** Lair distance from the crash site the search starts at. */
  radius: number;
}

export const BOSS_INFO: Record<BossId, BossInfo> = {
  brood_mother: { name: 'Brood Mother', biome: 'plains', radius: 110 },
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

/** No lair this close to the crash pod: you get to land before an Apex finds you. */
export const LAIR_MIN_RADIUS = APEX_WAKE * 2;

/**
 * Deterministic lair spot: scatter candidates over the world from the boss's preferred angle, and keep the
 * one in the right biome, on dry ground, nearest its preferred distance. Regions put biomes in different
 * directions, so the search covers every angle and distance. The wyrm takes the highest frost candidate.
 */
export function lairPosition(seed: number, boss: BossId): { x: number; z: number } {
  const info = BOSS_INFO[boss];
  const base = seedAngle(seed) + BOSS_IDS.indexOf(boss) * 2.4;
  const scale = worldRadius(seed) / CLASSIC_RADIUS;
  let best: { x: number; z: number; h: number; off: number } | null = null;
  for (let i = 0; i < 1500; i++) {
    const a = base + i * GOLDEN;
    // Wide worlds spread the lairs out in proportion; classic worlds have scale 1.
    const r = (LAIR_MIN_RADIUS + ((i * 13) % 37) * 9) * scale;
    const x = Math.cos(a) * r;
    const z = Math.sin(a) * r;
    const h = terrainHeight(seed, x, z);
    if (biomeAt(seed, x, z, h) !== info.biome || inAcid(seed, x, z, h)) continue;
    const off = Math.abs(r - info.radius * scale);
    if (!best || (boss === 'wyrm' ? h > best.h : off < best.off)) best = { x, z, h, off };
  }
  if (!best) throw new Error(`No ${info.biome} spot found for the ${info.name}'s lair with seed ${seed}`);
  return { x: best.x, z: best.z };
}
