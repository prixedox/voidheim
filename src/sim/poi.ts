// Points of interest: data spires, ruins, dungeon entrances, spore nests, scavenger camps. Deterministic. Pure.
import { BOSS_IDS, BOSS_INFO, type BossId } from './bosses';
import type { DungeonKind } from './dungeon';
import type { Inventory, Item } from './items';
import { mulberry32 } from './rng';
import { biomeAt, CLASSIC_RADIUS, inAcid, terrainHeight, worldRadius, type Biome } from './terrain';

export type PoiKind = 'spire' | 'ruin' | 'vault' | 'nest' | 'camp' | 'crypt' | 'icecave' | 'hive' | 'trader';
export const POI_NAMES: Record<PoiKind, string> = {
  spire: 'Signal Relay', ruin: 'Ruin', vault: 'Relay Vault', nest: 'Spore Nest', camp: 'Scavenger Camp',
  crypt: 'Overgrown Wreck', icecave: 'Buried Habitat', hive: 'Hive Tunnel', trader: 'Salvager',
};

/** Entrances and the dungeon each leads into. The vault's door needs the Spore Key first. */
export const POI_DUNGEON: Partial<Record<PoiKind, DungeonKind>> = { crypt: 'crypt', vault: 'drowned', icecave: 'icecave', hive: 'hive' };

export interface Poi {
  id: number;
  kind: PoiKind;
  x: number;
  z: number;
  /** Facing in radians (vault doors, ruin walls). */
  rot: number;
  biome: Biome;
  /** Spires reveal one boss's lair. */
  reveals?: BossId;
}

/** Half-size of a vault's square footprint. */
export const VAULT_HALF = 5;
export const NEST_HP = 150;
export const POI_CLEAR_RADIUS: Record<PoiKind, number> = { spire: 4, ruin: 8, vault: 8, nest: 4, camp: 10, crypt: 6, icecave: 6, hive: 6, trader: 10 };

const COUNTS: { kind: PoiKind; biome: Biome; n: number }[] = [
  { kind: 'ruin', biome: 'plains', n: 3 },
  { kind: 'ruin', biome: 'forest', n: 4 },
  { kind: 'nest', biome: 'forest', n: 9 },
  { kind: 'vault', biome: 'marsh', n: 6 },
  { kind: 'ruin', biome: 'frost', n: 2 },
  { kind: 'camp', biome: 'wastes', n: 6 },
  { kind: 'ruin', biome: 'wastes', n: 3 },
  // Appended last so older POIs keep their places for a given seed.
  { kind: 'crypt', biome: 'forest', n: 4 },
  { kind: 'icecave', biome: 'frost', n: 3 },
  { kind: 'hive', biome: 'wastes', n: 3 },
  // The salvager sets down in the forest, as Valheim's trader does.
  { kind: 'trader', biome: 'forest', n: 1 },
];
const SPIRES_PER_BOSS = 2;
/** How many times a classic world's sites a wide world has. */
const WIDE_SITE_SCALE = 7;

/** Lairs first, then POIs at least this far from any other feature. */
const MIN_SPACING = 30;

export function generatePois(seed: number, lairs: Record<BossId, { x: number; z: number }>): Poi[] {
  const rand = mulberry32(seed * 104729 + 3);
  const pois: Poi[] = [];
  const taken = BOSS_IDS.map((b) => lairs[b]);
  const place = (kind: PoiKind, biome: Biome, reveals?: BossId): void => {
    for (let attempt = 0; attempt < 4000; attempt++) {
      const a = rand() * Math.PI * 2;
      const r = 20 + Math.sqrt(rand()) * (worldRadius(seed) - 30);
      const x = Math.cos(a) * r;
      const z = Math.sin(a) * r;
      const rot = rand() * Math.PI * 2;
      const h = terrainHeight(seed, x, z);
      if (biomeAt(seed, x, z, h) !== biome || inAcid(seed, x, z, h)) continue;
      // Vaults need flat-ish dry ground around them, not just at the centre.
      if (kind === 'vault' && [[-1, -1], [1, -1], [-1, 1], [1, 1]].some(([dx, dz]) => inAcid(seed, x + dx * VAULT_HALF, z + dz * VAULT_HALF))) continue;
      if (taken.some((t) => Math.hypot(t.x - x, t.z - z) < MIN_SPACING)) continue;
      taken.push({ x, z });
      pois.push({ id: pois.length + 1, kind, x, z, rot, biome, ...(reveals ? { reveals } : {}) });
      return;
    }
    throw new Error(`Could not place a ${kind} in the ${biome} for seed ${seed}`);
  };
  for (const b of BOSS_IDS) for (let i = 0; i < SPIRES_PER_BOSS; i++) place('spire', BOSS_INFO[b].biome, b);
  // Wide worlds get more of every site (about half as dense as a classic world, so there's room between),
  // and up to three salvagers; the relays stay two per Apex, as the story has them.
  const scale = worldRadius(seed) === CLASSIC_RADIUS ? 1 : WIDE_SITE_SCALE;
  for (const c of COUNTS) for (let i = 0; i < (c.kind === 'trader' ? Math.min(3, c.n * scale) : c.n * scale); i++) place(c.kind, c.biome);
  return pois;
}

export const RUIN_LOOT: Partial<Record<Biome, [Item, number, number][]>> = {
  plains: [['flint', 3, 6], ['chitin', 2, 4], ['hide', 1, 3], ['medkit', 1, 1], ['flint_bolt', 10, 20], ['relic', 1, 1], ['data_chip', 2, 4]],
  forest: [['resin', 2, 4], ['stannite', 2, 4], ['oxyfern', 2, 4], ['ancient_spore', 1, 1], ['medkit', 1, 2], ['relic', 1, 2], ['data_chip', 3, 6]],
  frost: [['obsidian', 2, 4], ['frost_pelt', 1, 3], ['ironite_bolt', 10, 20], ['o2_canister', 1, 1], ['relic', 1, 2], ['void_pearl', 1, 1]],
  wastes: [['crystal', 1, 3], ['obsidian', 2, 4], ['shard_totem', 1, 1], ['ironite_bolt', 10, 20], ['void_pearl', 1, 2], ['data_chip', 4, 8]],
};

/** What a POI's crate holds. Deterministic per seed and POI. */
export function crateLoot(seed: number, poi: Poi): Inventory {
  const rand = mulberry32(seed * 31 + poi.id * 7777);
  const roll = (lo: number, hi: number) => lo + Math.floor(rand() * (hi - lo + 1));
  if (poi.kind === 'camp') return { shard_totem: 1, crystal: roll(1, 2), shardback_plate: roll(1, 2), ember_pepper: roll(2, 3), void_pearl: 1 };
  const table = RUIN_LOOT[poi.biome];
  if (!table) throw new Error(`No ruin loot for the ${poi.biome}`);
  const inv: Inventory = {};
  for (let i = 0; i < 3; i++) {
    const [item, lo, hi] = table[Math.floor(rand() * table.length)];
    inv[item] = (inv[item] ?? 0) + roll(lo, hi);
  }
  return inv;
}
