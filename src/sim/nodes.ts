// Harvestable resource nodes and pickables: what they drop, what tool they need, where they grow. Pure.
import type { Item } from './items';
import { biomeAt, CLASSIC_RADIUS, inAcid, regionAt, terrainHeight, worldRadius, type Biome } from './terrain';
import { mulberry32 } from './rng';

export type NodeKind =
  | 'shroom' | 'rock' | 'flint' | 'berry' | 'sporetree' | 'ferrite' | 'stannite' | 'oxyfern' | 'sporepod'
  | 'moss' | 'tuber' | 'salvage' | 'argentite' | 'obsidian' | 'egg' | 'crystal' | 'bone' | 'frostcap';

/** `pick` nodes are taken with E; the rest are hit with a tool of the right kind and tier. */
export type HarvestMethod = 'chop' | 'mine' | 'pick';

export interface Drop {
  item: Item;
  qty: number;
  /** 0..1, default 1. */
  chance?: number;
}

export interface NodeDef {
  label: string;
  hp: number;
  method: HarvestMethod;
  tier: number;
  drops: Drop[];
  /** Collision radius; 0 means you walk through it. */
  radius: number;
  respawn: number;
  /** Only visible with a Resonator worn. */
  hidden?: true;
}

export const NODE_DEFS: Record<NodeKind, NodeDef> = {
  shroom: { label: 'Fungal Stalk', hp: 30, method: 'chop', tier: 0, drops: [{ item: 'biomass', qty: 3 }, { item: 'spore_seed', qty: 1, chance: 0.2 }], radius: 0.3, respawn: 300 },
  rock: { label: 'Boulder', hp: 40, method: 'mine', tier: 0, drops: [{ item: 'regolith', qty: 3 }, { item: 'flint', qty: 1, chance: 0.3 }], radius: 1.0, respawn: 400 },
  flint: { label: 'Shard Flint', hp: 0, method: 'pick', tier: 0, drops: [{ item: 'flint', qty: 2 }], radius: 0, respawn: 600 },
  berry: { label: 'Glowberry Bush', hp: 0, method: 'pick', tier: 0, drops: [{ item: 'glowberry', qty: 3 }, { item: 'sunroot', qty: 1, chance: 0.5 }], radius: 0, respawn: 600 },
  sporetree: { label: 'Sporewood Tree', hp: 120, method: 'chop', tier: 0, drops: [{ item: 'sporewood', qty: 5 }, { item: 'resin', qty: 2, chance: 0.6 }], radius: 0.9, respawn: 900 },
  ferrite: { label: 'Ferrite Vein', hp: 80, method: 'mine', tier: 1, drops: [{ item: 'ferrite', qty: 3 }], radius: 1.1, respawn: 900 },
  stannite: { label: 'Stannite Vein', hp: 80, method: 'mine', tier: 1, drops: [{ item: 'stannite', qty: 2 }], radius: 1.1, respawn: 900 },
  oxyfern: { label: 'Oxyfern', hp: 0, method: 'pick', tier: 0, drops: [{ item: 'oxyfern', qty: 2 }], radius: 0, respawn: 600 },
  sporepod: { label: 'Spore Pod', hp: 0, method: 'pick', tier: 0, drops: [{ item: 'spore_seed', qty: 2 }, { item: 'violet_bean', qty: 1, chance: 0.5 }], radius: 0, respawn: 600 },
  moss: { label: 'Bog Moss', hp: 0, method: 'pick', tier: 0, drops: [{ item: 'bog_moss', qty: 2 }, { item: 'bog_rice', qty: 2, chance: 0.6 }], radius: 0, respawn: 600 },
  tuber: { label: 'Marsh Tuber', hp: 0, method: 'pick', tier: 0, drops: [{ item: 'tuber', qty: 2 }], radius: 0, respawn: 600 },
  salvage: { label: 'Salvage Heap', hp: 120, method: 'mine', tier: 2, drops: [{ item: 'salvage', qty: 4 }], radius: 1.0, respawn: 1800 },
  argentite: { label: 'Argentite Vein', hp: 160, method: 'mine', tier: 3, drops: [{ item: 'argentite_ore', qty: 3 }], radius: 1.1, respawn: 1200, hidden: true },
  obsidian: { label: 'Obsidian', hp: 100, method: 'mine', tier: 2, drops: [{ item: 'obsidian', qty: 2 }], radius: 1.0, respawn: 900 },
  egg: { label: 'Wyrm Egg', hp: 0, method: 'pick', tier: 0, drops: [{ item: 'wyrm_egg', qty: 1 }], radius: 0, respawn: 1800 },
  crystal: { label: 'Void Crystal', hp: 160, method: 'mine', tier: 4, drops: [{ item: 'crystal', qty: 2 }], radius: 0.8, respawn: 1200 },
  frostcap: { label: 'Frostcap', hp: 0, method: 'pick', tier: 0, drops: [{ item: 'frostcap', qty: 2 }], radius: 0, respawn: 900 },
  bone: { label: 'Fossil Bone', hp: 0, method: 'pick', tier: 0, drops: [{ item: 'fossil_bone', qty: 1 }], radius: 0, respawn: 1800 },
};

/** Nodes per square metre and the weighted mix, per biome. */
export const BIOME_NODES: Record<Biome, { density: number; mix: [NodeKind, number][] }> = {
  plains: { density: 1 / 140, mix: [['shroom', 30], ['rock', 30], ['flint', 15], ['berry', 15]] },
  forest: { density: 1 / 85, mix: [['sporetree', 32], ['shroom', 8], ['rock', 14], ['ferrite', 12], ['stannite', 8], ['oxyfern', 10], ['sporepod', 10], ['berry', 6]] },
  marsh: { density: 1 / 140, mix: [['moss', 25], ['tuber', 20], ['rock', 12], ['shroom', 10], ['bone', 4]] },
  frost: { density: 1 / 160, mix: [['rock', 35], ['obsidian', 20], ['argentite', 18], ['egg', 5], ['frostcap', 8]] },
  wastes: { density: 1 / 160, mix: [['rock', 30], ['crystal', 25], ['flint', 10], ['obsidian', 10], ['shroom', 4]] },
  edge: { density: 0, mix: [] },
};

export interface NodeSpawn {
  kind: NodeKind;
  x: number;
  z: number;
  /** 0..1 size variation. */
  scale: number;
  rot: number;
}

function pick(mix: [NodeKind, number][], roll: number): NodeKind {
  const total = mix.reduce((s, [, w]) => s + w, 0);
  let acc = 0;
  for (const [k, w] of mix) {
    acc += w / total;
    if (roll < acc) return k;
  }
  return mix[mix.length - 1][0];
}

/**
 * Scatter nodes by rejection sampling: each candidate keeps itself with the probability its biome's
 * density allows. `blocked` keeps the crash site, lairs and POIs clear.
 */
export function generateNodes(seed: number, blocked: (x: number, z: number) => boolean): NodeSpawn[] {
  const rand = mulberry32(seed * 7919 + 1);
  const maxDensity = Math.max(...Object.values(BIOME_NODES).map((b) => b.density));
  const radius = worldRadius(seed);
  const area = Math.PI * radius * radius;
  const candidates = Math.round(area * maxDensity);
  const out: NodeSpawn[] = [];
  for (let i = 0; i < candidates; i++) {
    const a = rand() * Math.PI * 2;
    const r = Math.sqrt(rand()) * (radius - 4);
    const x = Math.cos(a) * r;
    const z = Math.sin(a) * r;
    const keep = rand();
    const roll = rand();
    const scale = rand();
    if (r < 10 || blocked(x, z)) continue;
    const h = terrainHeight(seed, x, z);
    const biome = biomeAt(seed, x, z, h);
    const b = BIOME_NODES[biome];
    if (keep > b.density / maxDensity) continue;
    const kind = pick(b.mix, roll);
    // Only water plants grow in acid.
    if (inAcid(seed, x, z, h) && kind !== 'moss' && kind !== 'tuber') continue;
    out.push({ kind, x, z, scale, rot: scale * Math.PI * 2 });
  }
  // Wide worlds' forests are woods: more spore trees and mushrooms, from their own dice and appended after
  // everything else, so the nodes before them (and saved references to them) never move.
  if (radius !== CLASSIC_RADIUS) {
    const more = mulberry32(seed * 7919 + 77);
    const extra = Math.round(area * WOODS_DENSITY);
    for (let i = 0; i < extra; i++) {
      const a = more() * Math.PI * 2;
      const r = Math.sqrt(more()) * (radius - 4);
      const x = Math.cos(a) * r;
      const z = Math.sin(a) * r;
      const roll = more();
      const scale = more();
      // The region is cheap to ask; height only for spots that are forest region at all.
      if (r < 10 || regionAt(seed, x, z) !== 'forest' || blocked(x, z)) continue;
      const h = terrainHeight(seed, x, z);
      if (biomeAt(seed, x, z, h) !== 'forest' || inAcid(seed, x, z, h)) continue;
      out.push({ kind: roll < 0.75 ? 'sporetree' : 'shroom', x, z, scale, rot: scale * Math.PI * 2 });
    }
  }
  return out;
}

/** Extra trees per square metre of a wide world, kept where it's forest (about one tree to 40 m² there). */
const WOODS_DENSITY = 1 / 40;

export function rollDrops(def: NodeDef, rand: () => number): [Item, number][] {
  return def.drops.filter((d) => d.chance === undefined || rand() < d.chance).map((d) => [d.item, d.qty]);
}
