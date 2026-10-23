// The progression ladder must be climbable: each boss's offering and the gear its biome demands
// can be got from earlier biomes and earlier bosses only. Catches gating deadlocks without a playthrough.
import { describe, expect, it } from 'vitest';
import { BOSS_IDS, BOSS_INFO, type BossId } from './bosses';
import { PIECES } from './build';
import { CREATURES, SPAWNS, type CreatureKind } from './creatures';
import { GEAR, GEAR_IDS, type GearId } from './gear';
import { ITEMS, type Cost, type Item } from './items';
import { BIOME_NODES, NODE_DEFS } from './nodes';
import { crateLoot, RUIN_LOOT, type Poi } from './poi';
import { DUNGEON_KINDS, DUNGEONS } from './dungeon';
import { RECIPES } from './recipes';
import { COOKS, PROCESSORS, type ProcessorKind } from './stations';
import { SHOP } from './trader';
import type { Biome } from './terrain';

const BIOME_ORDER: Biome[] = ['plains', 'forest', 'marsh', 'frost', 'wastes'];
const BOSS_CREATURE: Record<BossId, CreatureKind> = { brood_mother: 'mother', elder: 'elder', leviathan: 'leviathan', wyrm: 'wyrm', queen: 'queen' };
const EXTENSIONS = ['tool_rack', 'power_coupler', 'precision_lathe'] as const;

interface Reach {
  items: Set<Item>;
  gear: Set<GearId>;
}

/** Everything obtainable with these biomes open and these bosses beaten, iterated to a fixed point. */
function reachable(biomes: Biome[], beaten: BossId[]): Reach {
  const items = new Set<Item>();
  const gear = new Set<GearId>(['multitool']);
  const has = (c: Cost) => Object.keys(c).every((i) => items.has(i as Item));
  const tier = (kind: 'chop' | 'mine') => Math.max(-1, ...[...gear].map((g) => GEAR[g].harvest?.[kind]?.tier ?? -1));
  const worn = (effect: string) => [...gear].some((g) => GEAR[g].effect === effect);
  const fakePoi = (kind: Poi['kind'], biome: Biome): Poi => ({ id: 1, kind, x: 0, z: 0, rot: 0, biome });
  for (let changed = true; changed; ) {
    const before = items.size + gear.size;
    const gain = (list: Iterable<Item>) => { for (const i of list) items.add(i); };
    for (const b of biomes) {
      for (const [kind] of BIOME_NODES[b].mix) {
        const def = NODE_DEFS[kind];
        if (def.hidden && !worn('resonator')) continue;
        if (def.method !== 'pick' && tier(def.method) < def.tier) continue;
        gain(def.drops.map((d) => d.item));
      }
      for (const [kind] of [...SPAWNS[b].day, ...SPAWNS[b].night]) gain(CREATURES[kind].drops.map((d) => d.item));
      gain((RUIN_LOOT[b] ?? []).map(([i]) => i));
      if (b === 'wastes') gain(Object.keys(crateLoot(1, fakePoi('camp', b))) as Item[]);
      for (const kind of DUNGEON_KINDS) {
        const d = DUNGEONS[kind];
        // The Drowned Vault's door needs the Elder's Spore Key.
        if (d.biome !== b || (kind === 'drowned' && !items.has('spore_key'))) continue;
        gain([...d.chest.map(([i]) => i), ...(Object.keys(d.reward) as Item[])]);
        for (const c of [...d.guards, d.miniboss]) gain(CREATURES[c].drops.map((x) => x.item));
        if (d.salvage && tier('mine') >= NODE_DEFS.salvage.tier) gain(NODE_DEFS.salvage.drops.map((x) => x.item));
      }
    }
    for (const boss of beaten) gain(CREATURES[BOSS_CREATURE[boss]].drops.map((d) => d.item));
    const pieceOf: Record<ProcessorKind, keyof typeof PIECES> = { smelter: 'smelter', kiln: 'kiln', furnace: 'blast_furnace', fermenter: 'fermenter' };
    for (const [kind, def] of Object.entries(PROCESSORS) as [ProcessorKind, (typeof PROCESSORS)[ProcessorKind]][]) {
      if (!has(PIECES[pieceOf[kind]].cost) || (def.fuel !== null && !items.has(def.fuel))) continue;
      for (const [input, made] of Object.entries(def.recipes)) if (items.has(input as Item) && made) items.add(made[0]);
    }
    // The trader sits in the forest; data chips buy anything on the shelf.
    if (biomes.includes('forest') && items.has('data_chip')) for (const o of SHOP) items.add(o.item);
    const stove = has(PIECES.stove.cost);
    if (stove) for (const [raw, cooked] of Object.entries(COOKS)) if (items.has(raw as Item)) items.add(cooked);
    const fabricator = has(PIECES.fabricator.cost) ? 1 + EXTENSIONS.filter((e) => has(PIECES[e].cost)).length : 1;
    const forge = has(PIECES.forge.cost) ? 1 : 0;
    const levels = { fabricator, stove: stove ? (has(PIECES.cooking_pot.cost) ? 2 : 1) : 0, forge };
    for (const r of RECIPES) {
      if (levels[r.station] < r.level || !has(r.cost)) continue;
      if (r.output.kind === 'gear') gear.add(r.output.gear);
      if (r.output.kind === 'item') items.add(r.output.item);
    }
    changed = items.size + gear.size !== before;
  }
  return { items, gear };
}

/** What a boss's biome needs before the next rung: tools to mine its key ore and gear to survive it. */
const RUNG_NEEDS: Record<BossId, { gear: GearId[]; items: Item[] }> = {
  brood_mother: { gear: ['mandible_pick'], items: ['mandible'] },
  elder: { gear: ['duralloy_pick', 'duralloy_axe', 'mycelial_maul'], items: ['spore_key', 'ferrite_bar', 'stannite_bar'] },
  leviathan: { gear: ['ironite_pick', 'filter_mask', 'resonator', 'sentinel_harpoon'], items: ['ironite', 'leviathan_gland'] },
  wyrm: { gear: ['argentite_pick', 'thermal_cloak', 'fang_blade'], items: ['argentite', 'wyrm_scale'] },
  queen: { gear: ['crystal_lance', 'void_blade', 'tyrant_aegis'], items: ['crystal', 'hive_core'] },
};

describe('progression ladder', () => {
  it('each boss can be summoned from earlier biomes and bosses only', () => {
    BOSS_IDS.forEach((boss, i) => {
      const biome = BOSS_INFO[boss].biome;
      expect(biome).toBe(BIOME_ORDER[i]);
      const r = reachable(BIOME_ORDER.slice(0, i + 1), BOSS_IDS.slice(0, i));
      const missing = Object.keys(BOSS_INFO[boss].offering).filter((it) => !r.items.has(it as Item));
      expect(missing, `${boss} offering unobtainable`).toEqual([]);
    });
  });

  it('beating each boss unlocks what the next rung needs', () => {
    BOSS_IDS.forEach((boss, i) => {
      const r = reachable(BIOME_ORDER.slice(0, i + 1), BOSS_IDS.slice(0, i + 1));
      const need = RUNG_NEEDS[boss];
      expect(need.gear.filter((g) => !r.gear.has(g)), `${boss} rung gear`).toEqual([]);
      expect(need.items.filter((it) => !r.items.has(it)), `${boss} rung items`).toEqual([]);
    });
  });

  it('does not hand out the next rung early', () => {
    const plains = reachable(['plains'], []);
    expect(plains.items.has('ferrite_bar')).toBe(false);
    const preLeviathan = reachable(BIOME_ORDER.slice(0, 4), BOSS_IDS.slice(0, 2));
    expect(preLeviathan.items.has('argentite')).toBe(false);
    const preWyrm = reachable(BIOME_ORDER, BOSS_IDS.slice(0, 3));
    expect(preWyrm.gear.has('void_blade')).toBe(false);
  });

  it('every gear and every used item is obtainable once the queen falls', () => {
    const r = reachable(BIOME_ORDER, [...BOSS_IDS]);
    expect(GEAR_IDS.filter((g) => !r.gear.has(g))).toEqual([]);
    const used = new Set<string>([...RECIPES, ...Object.values(PIECES)].flatMap((x) => Object.keys(x.cost)));
    expect([...used].filter((i) => i in ITEMS && !r.items.has(i as Item))).toEqual([]);
  });
});
