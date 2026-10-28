// Creature stats, resistances, loot, star levels and spawn tables. Pure.
import type { Damage } from './gear';
import type { Resistances } from './combat';
import type { Drop } from './nodes';
import type { Biome } from './terrain';
import type { BossId } from './bosses';
import type { Item } from './items';

export type CreatureKind =
  | 'skitter' | 'drifter' | 'sporeling' | 'brute' | 'stalker' | 'leech' | 'blob' | 'husk'
  | 'ice_stalker' | 'golem' | 'shardback' | 'scavenger'
  | 'mother' | 'elder' | 'leviathan' | 'wyrm' | 'queen'
  | 'warden' | 'sentinel' | 'matriarch' | 'tyrant'
  | 'hopper' | 'dart_wasp' | 'nightfang' | 'thornfang' | 'spore_wolf' | 'bog_spitter' | 'swamp_raptor' | 'strider'
  | 'frost_wasp' | 'glacier_stego' | 'tusker' | 'shard_wasp' | 'dune_raptor' | 'void_rex' | 'dune_runner'
  | 'lumen_hunter';

/**
 * melee: chase and bite. ranged: keep distance and shoot, bite if cornered. passive: graze, flee when hurt.
 * exploder: rush in and burst into a toxic cloud. boss: scripted in enemies.ts. miniboss: melee plus its `slam`.
 */
export type Behaviour = 'melee' | 'ranged' | 'passive' | 'exploder' | 'boss' | 'miniboss';

/** A miniboss's telegraphed area attack: a ring fills, then everything inside is hit. */
export interface Slam {
  radius: number;
  damage: Damage;
  every: number;
  /** Ring lands on the player instead of around the miniboss. */
  atTarget?: true;
  /** Calls two of these in with every slam. */
  summon?: CreatureKind;
}

export interface CreatureDef {
  name: string;
  hp: number;
  damage: Damage;
  speed: number;
  radius: number;
  reach: number;
  behaviour: Behaviour;
  resist: Resistances;
  drops: Drop[];
  /** Ranged attack: projectile damage, speed, preferred distance. */
  ranged?: { damage: Damage; speed: number; keepAway: number; every: number };
  /** Feed it this `feeds` times without spooking it to tame it. */
  /** Fed its food enough times, it's yours: it guards your base and forages into nearby crates. */
  tame?: { food: Item; feeds: number; forage: Partial<Record<Item, number>> };
  /** Tamed and saddled, it can be ridden at this speed (m/s). */
  mount?: { speed: number };
  /** Only moves inside acid. */
  aquatic?: true;
  /** Spawns in groups of this size. */
  pack?: number;
  /** Height of the star badge. */
  height: number;
  slam?: Slam;
}

const trophy = (item: Item): Drop => ({ item, qty: 1, chance: 0.1 });

export const CREATURES: Record<CreatureKind, CreatureDef> = {
  skitter: { name: 'Skitter', hp: 22, damage: { slash: 6 }, speed: 5.4, radius: 0.5, reach: 1.5, behaviour: 'melee', resist: {}, height: 1.3,
    drops: [{ item: 'chitin', qty: 1 }, { item: 'protein', qty: 1, chance: 0.5 }, trophy('trophy_skitter')] },
  drifter: { name: 'Drifter', hp: 30, damage: {}, speed: 6.5, radius: 0.7, reach: 1.5, behaviour: 'passive', resist: {}, height: 2.4, tame: { food: 'glowberry', feeds: 4, forage: { biomass: 2, glowberry: 1 } },
    drops: [{ item: 'hide', qty: 2 }, { item: 'protein', qty: 2 }, { item: 'trophy_drifter', qty: 1, chance: 0.5 }] },
  sporeling: { name: 'Sporeling', hp: 40, damage: { blunt: 6 }, speed: 4, radius: 0.5, reach: 1.4, behaviour: 'ranged', resist: { plasma: 1.5, toxin: 0 }, height: 1.4,
    ranged: { damage: { toxin: 9 }, speed: 14, keepAway: 10, every: 2.6 },
    drops: [{ item: 'resin', qty: 1, chance: 0.5 }, { item: 'spore_seed', qty: 1, chance: 0.5 }, { item: 'violet_bean', qty: 1, chance: 0.4 }, trophy('trophy_sporeling')] },
  brute: { name: 'Brute', hp: 110, damage: { blunt: 18 }, speed: 3.6, radius: 1.0, reach: 2.4, behaviour: 'melee', resist: { slash: 0.75 }, height: 2.6,
    drops: [{ item: 'chitin', qty: 3 }, { item: 'protein', qty: 2 }, trophy('trophy_brute')] },
  stalker: { name: 'Stalker', hp: 60, damage: { slash: 14 }, speed: 7.2, radius: 0.5, reach: 1.8, behaviour: 'melee', resist: { pierce: 0.75 }, height: 2.6,
    drops: [{ item: 'hide', qty: 1 }, { item: 'chitin', qty: 2 }, trophy('trophy_stalker')] },
  leech: { name: 'Leech', hp: 55, damage: { pierce: 6, toxin: 10 }, speed: 4, radius: 0.5, reach: 1.6, behaviour: 'melee', aquatic: true, resist: { toxin: 0 }, height: 1,
    drops: [{ item: 'ooze', qty: 2 }, trophy('trophy_leech')] },
  blob: { name: 'Blob', hp: 60, damage: { toxin: 10 }, speed: 3.2, radius: 0.9, reach: 1.6, behaviour: 'exploder', resist: { toxin: 0, slash: 0.5, pierce: 0.5, blunt: 2 }, height: 2,
    drops: [{ item: 'ooze', qty: 2 }, trophy('trophy_blob')] },
  husk: { name: 'Husk', hp: 140, damage: { slash: 22 }, speed: 3.4, radius: 0.5, reach: 2, behaviour: 'melee', resist: { pierce: 0.5, blunt: 1.5, toxin: 0 }, height: 2.3,
    drops: [{ item: 'fossil_bone', qty: 1, chance: 0.3 }, { item: 'salvage', qty: 1, chance: 0.3 }, trophy('trophy_husk')] },
  ice_stalker: { name: 'Ice Stalker', hp: 90, damage: { slash: 22 }, speed: 7, radius: 0.7, reach: 1.8, behaviour: 'melee', pack: 3, resist: { frost: 0, plasma: 1.5 }, height: 2,
    drops: [{ item: 'frost_pelt', qty: 1 }, { item: 'frost_meat', qty: 1 }, trophy('trophy_ice_stalker')] },
  golem: { name: 'Stone Golem', hp: 600, damage: { blunt: 60 }, speed: 2.4, radius: 1.4, reach: 3.5, behaviour: 'melee', resist: { pierce: 0.25, slash: 0.5, blunt: 1.5, frost: 0 }, height: 4.4,
    drops: [{ item: 'obsidian', qty: 6 }, trophy('trophy_golem')] },
  shardback: { name: 'Shardback', hp: 220, damage: { pierce: 30 }, speed: 4.2, radius: 1.0, reach: 2.2, behaviour: 'melee', resist: { pierce: 0.5, slash: 0.5, blunt: 1.5 }, height: 2.2,
    drops: [{ item: 'shardback_plate', qty: 2 }, trophy('trophy_shardback')] },
  scavenger: { name: 'Scavenger', hp: 120, damage: { slash: 25 }, speed: 4.6, radius: 0.5, reach: 1.8, behaviour: 'ranged', resist: { plasma: 1.5 }, height: 2,
    ranged: { damage: { blunt: 25 }, speed: 18, keepAway: 12, every: 3 },
    drops: [{ item: 'shard_totem', qty: 1, chance: 0.15 }, { item: 'crystal', qty: 1, chance: 0.3 }, { item: 'ember_pepper', qty: 1, chance: 0.3 }, trophy('trophy_scavenger')] },
  mother: { name: 'Brood Mother', hp: 600, damage: { slash: 18 }, speed: 3.4, radius: 2.0, reach: 3.2, behaviour: 'boss', resist: { pierce: 1.25 }, height: 4.5,
    drops: [{ item: 'mandible', qty: 1 }, { item: 'chitin', qty: 6 }, { item: 'protein', qty: 4 }] },
  elder: { name: 'Mycelial Elder', hp: 1800, damage: { blunt: 35 }, speed: 1.4, radius: 2.4, reach: 4.5, behaviour: 'boss', resist: { slash: 0.5, pierce: 0.5, plasma: 2, toxin: 0 }, height: 12,
    drops: [{ item: 'spore_key', qty: 1 }, { item: 'sporewood', qty: 10 }, { item: 'ancient_spore', qty: 2 }] },
  leviathan: { name: 'Bloated Leviathan', hp: 3000, damage: { blunt: 45 }, speed: 2.2, radius: 3.4, reach: 5, behaviour: 'boss', resist: { slash: 0.25, pierce: 0.25, blunt: 1.5, toxin: 0 }, height: 7.5,
    drops: [{ item: 'leviathan_gland', qty: 1 }, { item: 'ooze', qty: 10 }] },
  wyrm: { name: 'Frost Wyrm', hp: 4500, damage: { slash: 55 }, speed: 5, radius: 2.4, reach: 5, behaviour: 'boss', resist: { frost: 0, plasma: 1.5 }, height: 6,
    drops: [{ item: 'wyrm_scale', qty: 2 }, { item: 'frost_pelt', qty: 4 }] },
  queen: { name: 'Hive Queen', hp: 6000, damage: { pierce: 60 }, speed: 4.3, radius: 2.6, reach: 4.5, behaviour: 'boss', resist: { slash: 0.75, plasma: 1.5 }, height: 5.5,
    drops: [{ item: 'hive_core', qty: 1 }, { item: 'chitin', qty: 10 }] },
  // Drift Plains
  hopper: { name: 'Hopper', hp: 20, damage: {}, speed: 5, radius: 0.4, reach: 1, behaviour: 'passive', resist: {}, height: 0.9,
    drops: [{ item: 'protein', qty: 1 }, { item: 'hide', qty: 1, chance: 0.4 }] },
  dart_wasp: { name: 'Dart Wasp', hp: 18, damage: { pierce: 5 }, speed: 6, radius: 0.4, reach: 1.2, behaviour: 'ranged', resist: { blunt: 1.5 }, height: 1.6,
    ranged: { damage: { pierce: 7 }, speed: 20, keepAway: 9, every: 2.4 }, drops: [{ item: 'chitin', qty: 1 }] },
  nightfang: { name: 'Nightfang', hp: 35, damage: { slash: 8 }, speed: 7, radius: 0.5, reach: 1.6, behaviour: 'melee', pack: 3, resist: {}, height: 1.4,
    drops: [{ item: 'hide', qty: 1 }, { item: 'protein', qty: 1, chance: 0.6 }] },
  // Spore Forest
  thornfang: { name: 'Thornfang', hp: 220, damage: { slash: 28 }, speed: 6.5, radius: 0.9, reach: 2.2, behaviour: 'melee', resist: { pierce: 0.75, toxin: 0.5 }, height: 3,
    drops: [{ item: 'chitin', qty: 4 }, { item: 'hide', qty: 2 }, { item: 'resin', qty: 2 }] },
  spore_wolf: { name: 'Spore Wolf', hp: 70, damage: { slash: 14, toxin: 4 }, speed: 7.5, radius: 0.6, reach: 1.8, behaviour: 'melee', pack: 3, resist: { toxin: 0 }, height: 1.8,
    drops: [{ item: 'hide', qty: 2 }, { item: 'protein', qty: 1 }] },
  // Acid Marsh
  bog_spitter: { name: 'Bog Spitter', hp: 80, damage: { toxin: 10 }, speed: 3.5, radius: 0.7, reach: 1.6, behaviour: 'ranged', resist: { toxin: 0, blunt: 1.5 }, height: 1.6,
    ranged: { damage: { toxin: 14 }, speed: 14, keepAway: 11, every: 2.8 }, drops: [{ item: 'ooze', qty: 2 }, { item: 'bog_rice', qty: 1, chance: 0.4 }] },
  swamp_raptor: { name: 'Swamp Raptor', hp: 110, damage: { slash: 22 }, speed: 7, radius: 0.6, reach: 2, behaviour: 'melee', pack: 3, resist: { toxin: 0.5 }, height: 2.2,
    drops: [{ item: 'hide', qty: 2 }, { item: 'protein', qty: 2 }] },
  strider: { name: 'Bog Strider', hp: 300, damage: { blunt: 20 }, speed: 4, radius: 1.2, reach: 2.4, behaviour: 'passive', resist: { toxin: 0 }, height: 4,
    tame: { food: 'tuber', feeds: 5, forage: { tuber: 1, bog_moss: 2 } },
    drops: [{ item: 'hide', qty: 4 }, { item: 'protein', qty: 4 }] },
  // Frost Peaks
  frost_wasp: { name: 'Frost Wasp', hp: 70, damage: { pierce: 12, frost: 6 }, speed: 6.5, radius: 0.5, reach: 1.4, behaviour: 'ranged', resist: { frost: 0, plasma: 1.5 }, height: 1.8,
    ranged: { damage: { pierce: 14, frost: 12 }, speed: 22, keepAway: 12, every: 2.4 }, drops: [{ item: 'chitin', qty: 2 }, { item: 'frost_pelt', qty: 1, chance: 0.3 }] },
  glacier_stego: { name: 'Glacier Stego', hp: 650, damage: { blunt: 50, frost: 15 }, speed: 3.2, radius: 1.6, reach: 3.4, behaviour: 'melee', resist: { frost: 0, slash: 0.6, pierce: 0.6, blunt: 1.25 }, height: 4,
    drops: [{ item: 'frost_pelt', qty: 3 }, { item: 'obsidian', qty: 4 }, { item: 'frost_meat', qty: 3 }] },
  tusker: { name: 'Tusker', hp: 400, damage: { blunt: 35 }, speed: 4, radius: 1.3, reach: 2.6, behaviour: 'passive', resist: { frost: 0 }, height: 3,
    tame: { food: 'frostcap', feeds: 5, forage: { frostcap: 1, frost_pelt: 1 } },
    drops: [{ item: 'frost_pelt', qty: 3 }, { item: 'frost_meat', qty: 4 }] },
  // Shard Wastes
  shard_wasp: { name: 'Shard Wasp', hp: 110, damage: { pierce: 20 }, speed: 7, radius: 0.5, reach: 1.4, behaviour: 'ranged', resist: { pierce: 0.5, plasma: 1.5 }, height: 1.8,
    ranged: { damage: { pierce: 20, plasma: 10 }, speed: 24, keepAway: 13, every: 2.2 }, drops: [{ item: 'chitin', qty: 2 }, { item: 'crystal', qty: 1, chance: 0.25 }] },
  dune_raptor: { name: 'Dune Raptor', hp: 160, damage: { slash: 30 }, speed: 8, radius: 0.6, reach: 2, behaviour: 'melee', pack: 3, resist: { plasma: 1.25 }, height: 2.2,
    drops: [{ item: 'hide', qty: 2 }, { item: 'protein', qty: 2 }, { item: 'ember_pepper', qty: 1, chance: 0.3 }] },
  void_rex: { name: 'Void Rex', hp: 1100, damage: { pierce: 60 }, speed: 4.5, radius: 1.6, reach: 3.2, behaviour: 'melee', resist: { pierce: 0.6, slash: 0.8, plasma: 1.5 }, height: 4.5,
    drops: [{ item: 'shardback_plate', qty: 3 }, { item: 'crystal', qty: 2 }, { item: 'protein', qty: 5 }] },
  // Events: out only on hunters' nights, when both moons are dark.
  lumen_hunter: { name: 'Lumen Hunter', hp: 60, damage: { slash: 12 }, speed: 7.5, radius: 0.6, reach: 1.7, behaviour: 'melee', pack: 3, resist: { plasma: 0.75 }, height: 1.6,
    drops: [{ item: 'lumen_gland', qty: 1, chance: 0.6 }, { item: 'protein', qty: 1 }] },
  dune_runner: { name: 'Dune Runner', hp: 350, damage: { blunt: 25 }, speed: 5, radius: 1, reach: 2.2, behaviour: 'passive', resist: { plasma: 1.25 }, height: 3,
    tame: { food: 'ember_pepper', feeds: 5, forage: { ember_pepper: 1 } }, mount: { speed: 11 },
    drops: [{ item: 'hide', qty: 3 }, { item: 'protein', qty: 3 }] },
  // Dungeon minibosses guard each dungeon's reward room.
  warden: { name: 'Spore Warden', hp: 900, damage: { blunt: 24 }, speed: 3.2, radius: 1.2, reach: 2.8, behaviour: 'miniboss', height: 3.6,
    resist: { toxin: 0, plasma: 1.5, slash: 0.75 }, slam: { radius: 5, damage: { toxin: 20, blunt: 15 }, every: 7 },
    drops: [{ item: 'warden_heart', qty: 1 }, { item: 'sporewood', qty: 8 }, { item: 'resin', qty: 4 }] },
  sentinel: { name: 'Drowned Sentinel', hp: 1500, damage: { slash: 32 }, speed: 3, radius: 1.2, reach: 3, behaviour: 'miniboss', height: 3.8,
    resist: { pierce: 0.5, blunt: 1.5, toxin: 0 }, slam: { radius: 6, damage: { blunt: 40 }, every: 8 },
    drops: [{ item: 'sentinel_core', qty: 1 }, { item: 'salvage', qty: 6 }, { item: 'ooze', qty: 4 }] },
  matriarch: { name: 'Ice Matriarch', hp: 2200, damage: { slash: 40, frost: 15 }, speed: 6, radius: 1.1, reach: 2.4, behaviour: 'miniboss', height: 2.8,
    resist: { frost: 0, plasma: 1.5 }, slam: { radius: 3.5, damage: { pierce: 30, frost: 25 }, every: 6, atTarget: true },
    drops: [{ item: 'matriarch_fang', qty: 1 }, { item: 'frost_pelt', qty: 4 }, { item: 'frost_meat', qty: 4 }] },
  tyrant: { name: 'Hive Tyrant', hp: 3000, damage: { pierce: 50 }, speed: 3.8, radius: 1.6, reach: 3.2, behaviour: 'miniboss', height: 3.4,
    resist: { pierce: 0.5, slash: 0.75, blunt: 1.25 }, slam: { radius: 6, damage: { pierce: 45 }, every: 8, summon: 'skitter' },
    drops: [{ item: 'tyrant_carapace', qty: 1 }, { item: 'chitin', qty: 10 }, { item: 'crystal', qty: 3 }] },
};

export const BOSS_CREATURE: Record<BossId, CreatureKind> = {
  brood_mother: 'mother', elder: 'elder', leviathan: 'leviathan', wyrm: 'wyrm', queen: 'queen',
};

export const MAX_STARS = 2;

/** Stars multiply HP by (1 + stars), damage by 1.5^stars, and loot by (1 + stars). */
export function starHp(def: CreatureDef, stars: number): number {
  return def.hp * (1 + stars);
}

export function starDamage(d: Damage, stars: number): Damage {
  const k = Math.pow(1.5, stars);
  return Object.fromEntries(Object.entries(d).map(([t, v]) => [t, (v as number) * k])) as Damage;
}

/** Wildness for creatures that don't roam the open world: dungeon guards and swarms. */
export const SITE_WILDNESS = 0.5;

/** Stars come more often on wild ground (0 held … 1 far from it) and at night. */
export function rollStars(rand: () => number, night: boolean, wild: number): number {
  const two = 0.01 + 0.06 * wild + (night ? 0.03 : 0);
  const one = two + 0.04 + 0.22 * wild + (night ? 0.1 : 0);
  const r = rand();
  if (r < two) return 2;
  if (r < one) return 1;
  return 0;
}

export function rollCreatureDrops(def: CreatureDef, stars: number, rand: () => number): [Item, number][] {
  const mult = 1 + stars;
  return def.drops.filter((d) => d.chance === undefined || rand() < d.chance).map((d) => [d.item, d.qty * mult]);
}

/** Weighted roster per biome; night swaps in nastier mixes. Caps are how many roam near you at once. */
export const SPAWNS: Record<Biome, { day: [CreatureKind, number][]; night: [CreatureKind, number][]; cap: [number, number] }> = {
  plains: { day: [['skitter', 40], ['drifter', 30], ['hopper', 20], ['dart_wasp', 10]], night: [['skitter', 50], ['nightfang', 50]], cap: [3, 6] },
  forest: {
    day: [['sporeling', 25], ['brute', 12], ['stalker', 12], ['skitter', 10], ['drifter', 15], ['spore_wolf', 16], ['thornfang', 5], ['hopper', 5]],
    night: [['sporeling', 25], ['stalker', 30], ['brute', 20], ['spore_wolf', 25]], cap: [4, 7],
  },
  marsh: {
    day: [['leech', 22], ['blob', 22], ['husk', 26], ['bog_spitter', 15], ['strider', 15]],
    night: [['blob', 25], ['husk', 45], ['swamp_raptor', 30]], cap: [5, 8],
  },
  frost: { day: [['ice_stalker', 55], ['golem', 10], ['frost_wasp', 15], ['tusker', 15], ['glacier_stego', 5]], night: [['ice_stalker', 70], ['frost_wasp', 30]], cap: [4, 7] },
  wastes: {
    day: [['shardback', 25], ['scavenger', 20], ['brute', 15], ['shard_wasp', 15], ['dune_runner', 15], ['void_rex', 5], ['dune_raptor', 5]],
    night: [['shardback', 30], ['dune_raptor', 50], ['void_rex', 20]], cap: [6, 9],
  },
  edge: { day: [], night: [], cap: [0, 0] },
};

export function pickSpawn(table: [CreatureKind, number][], roll: number): CreatureKind | null {
  if (table.length === 0) return null;
  const total = table.reduce((s, [, w]) => s + w, 0);
  let acc = 0;
  for (const [k, w] of table) {
    acc += w / total;
    if (roll < acc) return k;
  }
  return table[table.length - 1][0];
}
