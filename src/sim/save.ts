// Save format + validation. The JSON comes from localStorage, so treat it as untrusted.
import { isItem, merge, type Cost, type Inventory, type Item } from './items';
import { GEAR, isGear, maxDurability, SLOTS, type GearInstance, type Slot } from './gear';
import { MAX_O2_TANKS, SUIT_MODULE_IDS, type Progress, type SuitModule } from './progress';
import { EVENT_INSIGHTS, newResearch, OBSERVED, recipeTech, TECH_IDS, type InsightId, type Research, type TechId } from './research';
import { gearRecipe, RECIPES } from './recipes';
import { canQueue, FAB_QUEUE_MAX } from './automation';
import { NODE_DEFS, type NodeKind } from './nodes';
import { PIECES, shapeOf, type PieceKind, type PlacedPiece } from './build';
import { BOSS_IDS, type BossId } from './bosses';
import { FOODS, MAX_FOODS, type ActiveFood, type FoodItem } from './food';
import type { DeathCache } from './death';
import { classicExplored, decodeExplored } from './explore';
import { MAX_SKILL, newSkills, SKILL_IDS, type Skills } from './skills';
import { CREATURES, MAX_STARS, type CreatureKind } from './creatures';
import type { Timed, TimedStatus } from './status';
import {
  BURNER_MAX_FUEL, ROVER_CARGO_KINDS, canCook, canPlant, canProcess, CHEST_MAX_KINDS, PORTAL_TAG_MAX, PROCESSORS, stateContents, STOVE_SLOTS, TURRET_AMMO, TURRET_MAX_AMMO, turretAmmo,
  type PieceState,
} from './stations';
import { decodeEdits, shiftClassicEdits, type SavedEdits } from './terraform';
import { LOG_IDS, type LogId } from './signal';
import { RECLAIM_MAX_RADIUS } from './reclaim';
import { METEORITE_HP } from './events';

export const SAVE_VERSION = 10;

/** Where you stand on a fresh world: in front of the crash pod, clear of its hull. */
export const SPAWN_Z = 8;
/** A fresh world starts in the morning (0.3 of a 360 s day). */
export const NEW_WORLD_TIME = 108;
/** Where an old base's materials wait after landing on a new world (see `landOnNewWorld`). */
export const SALVAGE_SPOT = { x: 4, z: 5 };

/** `y` is the height the piece was built at; null for v1 pieces, which the game re-derives at ground level. */
/** `open` is set only on open doors. */
export type SavedPiece = PlacedPiece & { hp: number; y: number | null; state?: PieceState; open?: true };

export interface Stats {
  deaths: number;
  kills: number;
  crafted: number;
}

export interface WorldState {
  /** Apex lifeforms whose territory a Signal Relay has revealed. */
  revealed: BossId[];
  /** POI ids whose crate was looted, nest destroyed, or vault opened. */
  looted: number[];
  nests: number[];
  vaults: number[];
  /** Depleted resource nodes as [node index, world time it regrows]. */
  depleted: [number, number][];
  /** Dungeon chests already opened, as "poiId:room". */
  dungeonChests: string[];
  /** Dungeon entrances whose miniboss is dead. */
  cleared: number[];
  /** Meteorites from showers, still waiting to be mined. */
  meteorites: Meteorite[];
  /** The crashed shuttle by the pod has been repaired. */
  shuttleRepaired: boolean;
}

export interface Meteorite {
  id: number;
  x: number;
  z: number;
  hp: number;
}

export interface TamedAnimal {
  /** Older saves only tamed drifters. */
  kind: CreatureKind;
  x: number;
  z: number;
  /** Mounts carry a saddle once you put one on. */
  saddled: boolean;
  stars: number;
  /** Seconds of being fed left. */
  fed: number;
}

export interface MapPin {
  x: number;
  z: number;
  label: string;
}

export const PIN_LABEL_MAX = 24;
export const MAX_PINS = 50;

export interface SaveData {
  version: typeof SAVE_VERSION;
  seed: number;
  /** `y` is feet height (which storey you stood on); null for migrated saves and new worlds. */
  player: { x: number; y: number | null; z: number };
  progress: Progress;
  skills: Skills;
  pieces: SavedPiece[];
  /** Seconds since the world began; drives the day/night cycle. */
  time: number;
  bossesDefeated: BossId[];
  caches: DeathCache[];
  foods: ActiveFood[];
  /** Base64 fog-of-war grid (see explore.ts); '' means nothing explored. */
  explored: string;
  stats: Stats;
  world: WorldState;
  tamed: TamedAnimal[];
  pins: MapPin[];
  /** Hint ids ORRA has already logged. */
  hints: string[];
  statuses: Timed;
  /** Respawn point set by sleeping in a bed; null means the crash pod. */
  spawn: { x: number; z: number } | null;
  /** Dug, raised, levelled and paved ground (see terraform.ts). */
  terrain: SavedEdits;
  /** The name of the pilot playing now. */
  pilot: string;
  /** The world's other pilots, waiting their turn (a world has up to MAX_PILOTS). */
  bench: BenchedPilot[];
}

/** A pilot not in play: their character and where they stood. */
export type BenchedPilot = Pick<SaveData, (typeof CHARACTER_FIELDS)[number] | 'player'> & { name: string };

export const MAX_PILOTS = 3;

function fail(path: string, expected: string): never {
  throw new Error(`Invalid save: ${path} should be ${expected}`);
}

function num(v: unknown, path: string): number {
  if (typeof v !== 'number' || !Number.isFinite(v)) fail(path, 'a finite number');
  return v;
}

function count(v: unknown, path: string): number {
  const n = num(v, path);
  if (n < 0 || !Number.isInteger(n)) fail(path, 'a non-negative integer');
  return n;
}

function obj(v: unknown, path: string): Record<string, unknown> {
  if (typeof v !== 'object' || v === null || Array.isArray(v)) fail(path, 'an object');
  return v as Record<string, unknown>;
}

function arr(v: unknown, path: string): unknown[] {
  if (!Array.isArray(v)) fail(path, 'an array');
  return v;
}

function item(v: unknown, path: string): Item {
  if (typeof v !== 'string' || !isItem(v)) fail(path, 'a known item');
  return v;
}

function inventory(v: unknown, path: string): Inventory {
  const inv: Inventory = {};
  for (const [key, val] of Object.entries(obj(v, path))) {
    const n = count(val, `${path}.${item(key, `${path}.${key}`)}`);
    if (n > 0) inv[key as Item] = n;
  }
  return inv;
}

/** Weapons retired in 4.6 (too close to Valheim's), and what each became. */
const RETIRED_GEAR: Record<string, GearInstance['id']> = {
  chitin_knife: 'shard_club',
  duralloy_knife: 'duralloy_blade',
  argentite_knife: 'argentite_blade',
  duralloy_battleaxe: 'duralloy_mace',
  shock_knuckles: 'duralloy_mace',
};

function gearInstance(v: unknown, path: string): GearInstance {
  const raw = obj(v, path);
  // A retired weapon comes back as its replacement, at full durability.
  const retired = typeof raw.id === 'string' ? RETIRED_GEAR[raw.id] : undefined;
  const o = retired ? { ...raw, id: retired, durability: maxDurability(GEAR[retired], count(raw.quality, `${path}.quality`)) } : raw;
  if (typeof o.id !== 'string' || !isGear(o.id)) fail(`${path}.id`, 'known gear');
  const def = GEAR[o.id];
  const quality = count(o.quality, `${path}.quality`);
  if (quality < 1 || quality > def.maxQuality) fail(`${path}.quality`, `1..${def.maxQuality}`);
  const durability = num(o.durability, `${path}.durability`);
  if (durability < 0 || durability > maxDurability(def, quality)) fail(`${path}.durability`, `0..${maxDurability(def, quality)}`);
  return { uid: count(o.uid, `${path}.uid`), id: o.id, quality, durability };
}

function equippedMap(v: unknown, path: string, gear: GearInstance[]): Partial<Record<Slot, number>> {
  const out: Partial<Record<Slot, number>> = {};
  for (const [slot, uid] of Object.entries(obj(v, path))) {
    if (!SLOTS.includes(slot as Slot)) fail(`${path}.${slot}`, `one of ${SLOTS.join(', ')}`);
    const g = gear.find((x) => x.uid === count(uid, `${path}.${slot}`));
    if (!g) fail(`${path}.${slot}`, 'the uid of carried gear');
    if (GEAR[g.id].slot !== slot) fail(`${path}.${slot}`, `gear that fits the ${slot} slot`);
    out[slot as Slot] = g.uid;
  }
  return out;
}

function gearList(v: unknown, path: string): GearInstance[] {
  const gear = arr(v, path).map((g, i) => gearInstance(g, `${path}[${i}]`));
  if (new Set(gear.map((g) => g.uid)).size !== gear.length) fail(path, 'gear with unique uids');
  return gear;
}

const SCAN_KEY = /^(creature|node|poi):[a-z_]+$/;

/** v6 kept a list of scanned kinds: each counts as scanned once, and nothing as studied yet. */
function researchOf(v: unknown, v6: boolean): Research {
  const o = obj(v, 'progress.research');
  const unlocked = arr(o.unlocked, 'progress.research.unlocked').map((t, i) => {
    if (typeof t !== 'string' || !TECH_IDS.includes(t as TechId)) fail(`progress.research.unlocked[${i}]`, 'a known tech');
    return t as TechId;
  });
  const data = count(o.data, 'progress.research.data');
  if (v6) {
    const seen: Record<string, number> = {};
    arr(o.scanned, 'progress.research.scanned').forEach((k, i) => {
      if (typeof k !== 'string' || !SCAN_KEY.test(k)) fail(`progress.research.scanned[${i}]`, '"creature:…", "node:…" or "poi:…"');
      seen[k] = 1;
    });
    return { ...newResearch(), data, unlocked, seen };
  }
  const seen = obj(o.seen, 'progress.research.seen');
  for (const [k, n] of Object.entries(seen)) {
    if (!SCAN_KEY.test(k)) fail(`progress.research.seen.${k}`, 'a key like "creature:…", "node:…" or "poi:…"');
    const max = k.startsWith('creature:') ? OBSERVED : 1;
    if (typeof n !== 'number' || !Number.isInteger(n) || n < 1 || n > max) fail(`progress.research.seen.${k}`, `a whole number in 1..${max}`);
  }
  const studied = arr(o.studied, 'progress.research.studied').map((k, i) => {
    if (typeof k !== 'string' || !(k in CREATURES)) fail(`progress.research.studied[${i}]`, 'a creature kind');
    return k as CreatureKind;
  });
  const insights = arr(o.insights, 'progress.research.insights').map((k, i) => {
    if (typeof k !== 'string' || !EVENT_INSIGHTS.includes(k as InsightId)) fail(`progress.research.insights[${i}]`, `one of ${EVENT_INSIGHTS.join(', ')}`);
    return k as InsightId;
  });
  // Saves from 5.0 came before Holder logs.
  const logs = o.logs === undefined ? [] : arr(o.logs, 'progress.research.logs').map((k, i) => {
    if (typeof k !== 'string' || !LOG_IDS.includes(k as LogId)) fail(`progress.research.logs[${i}]`, 'a known Holder log');
    return k as LogId;
  });
  return { data, unlocked, seen: seen as Record<string, number>, studied, insights, logs };
}

function modulesOf(v: unknown): SuitModule[] {
  return arr(v, 'progress.modules').map((m, i) => {
    if (typeof m !== 'string' || !SUIT_MODULE_IDS.includes(m as SuitModule)) fail(`progress.modules[${i}]`, `one of ${SUIT_MODULE_IDS.join(', ')}`);
    return m as SuitModule;
  });
}

/**
 * Characters from before research (v5 and older) keep the tech for everything they already own: the
 * recipes of their gear and their life support tiers.
 */
function grandfathered(p: Omit<Progress, 'research' | 'modules'>): Research {
  const r = newResearch();
  const techs = new Set<TechId>(r.unlocked);
  for (const g of p.gear) {
    const t = recipeTech(gearRecipe(g.id).id);
    if (t) techs.add(t);
  }
  for (let n = 1; n <= p.o2Tanks; n++) {
    const t = recipeTech(`o2tank_${n}`);
    if (t) techs.add(t);
  }
  return { ...r, unlocked: [...techs] };
}

/** `version` 5 is from before research existed; 6 kept research's scans as a list; 7 is the current shape. */
function progress(v: unknown, version: 5 | 6 | 7): Progress {
  const p = obj(v, 'progress');
  const gear = gearList(p.gear, 'progress.gear');
  const nextUid = count(p.nextUid, 'progress.nextUid');
  if (gear.some((g) => g.uid >= nextUid)) fail('progress.nextUid', 'greater than every gear uid');
  const o2Tanks = count(p.o2Tanks, 'progress.o2Tanks');
  if (o2Tanks > MAX_O2_TANKS) fail('progress.o2Tanks', `0..${MAX_O2_TANKS}`);
  const base = { inventory: inventory(p.inventory, 'progress.inventory'), gear, equipped: equippedMap(p.equipped, 'progress.equipped', gear), o2Tanks, nextUid };
  if (version === 5) return { ...base, modules: [], research: grandfathered(base) };
  return { ...base, modules: modulesOf(p.modules), research: researchOf(p.research, version === 6) };
}

function skills(v: unknown): Skills {
  const o = obj(v, 'skills');
  const out = newSkills();
  for (const id of SKILL_IDS) {
    // Skills added in later versions start at zero in older saves.
    if (o[id] === undefined) continue;
    const l = num(o[id], `skills.${id}`);
    if (l < 0 || l > MAX_SKILL) fail(`skills.${id}`, `0..${MAX_SKILL}`);
    out[id] = l;
  }
  return out;
}

export function placed(v: unknown, path: string): PlacedPiece {
  const o = obj(v, path);
  if (typeof o.kind !== 'string' || !(o.kind in PIECES)) fail(`${path}.kind`, 'a known piece');
  const rot = num(o.rot, `${path}.rot`);
  if (![0, 1, 2, 3].includes(rot)) fail(`${path}.rot`, '0..3');
  return { kind: o.kind as PieceKind, x: num(o.x, `${path}.x`), z: num(o.z, `${path}.z`), rot };
}

const STATE_KIND: Partial<Record<PieceKind, PieceState['kind']>> = {
  smelter: 'smelter', kiln: 'kiln', blast_furnace: 'furnace',
  stove: 'stove', chest: 'chest', landing_beacon: 'beacon', drill: 'drill', fabricator: 'fabqueue', reclaimer: 'reclaimer', biomass_burner: 'burner', battery: 'battery', grow_plot: 'plot', portal: 'portal', sled: 'sled', turret: 'turret',
};

export function pieceState(v: unknown, path: string, kind: PieceKind): PieceState | undefined {
  const expected = STATE_KIND[kind] ?? null;
  if (v === undefined) {
    // Fabricators had no state before production queues.
    if (expected === 'fabqueue') return { kind: 'fabqueue', queue: [], t: 0, output: {} };
    if (expected) fail(path, `${expected} state`);
    return undefined;
  }
  const o = obj(v, path);
  if (o.kind !== expected) fail(`${path}.kind`, expected ?? 'absent for this piece');
  switch (expected) {
    case 'smelter':
    case 'kiln':
    case 'furnace': {
      const def = PROCESSORS[expected];
      const output = inventory(o.output, `${path}.output`);
      const queue = arr(o.queue, `${path}.queue`).map((q, i) => {
        const it = item(q, `${path}.queue[${i}]`);
        if (!canProcess(expected, it)) fail(`${path}.queue[${i}]`, `something a ${def.name} processes`);
        return it;
      });
      if (queue.length > def.maxQueue) fail(`${path}.queue`, `at most ${def.maxQueue} items`);
      const fuel = count(o.fuel, `${path}.fuel`);
      if (fuel > def.maxFuel) fail(`${path}.fuel`, `0..${def.maxFuel}`);
      return { kind: expected, queue, fuel, timer: num(o.timer, `${path}.timer`), output };
    }
    case 'turret': {
      const ammo = inventory(o.ammo, `${path}.ammo`);
      for (const it of Object.keys(ammo)) if (!TURRET_AMMO.some(([a]) => a === it)) fail(`${path}.ammo.${it}`, 'a bolt type');
      if (turretAmmo({ kind: 'turret', ammo }) > TURRET_MAX_AMMO) fail(`${path}.ammo`, `at most ${TURRET_MAX_AMMO} bolts`);
      return { kind: 'turret', ammo };
    }
    case 'stove': {
      const slots = arr(o.slots, `${path}.slots`).map((c, i) => {
        const s = obj(c, `${path}.slots[${i}]`);
        const it = item(s.item, `${path}.slots[${i}].item`);
        if (!canCook(it)) fail(`${path}.slots[${i}].item`, 'a cookable item');
        return { item: it, t: num(s.t, `${path}.slots[${i}].t`) };
      });
      if (slots.length > STOVE_SLOTS) fail(`${path}.slots`, `at most ${STOVE_SLOTS} slots`);
      return { kind: 'stove', slots };
    }
    case 'chest': {
      const inv = inventory(o.inventory, `${path}.inventory`);
      if (Object.keys(inv).length > CHEST_MAX_KINDS) fail(`${path}.inventory`, `at most ${CHEST_MAX_KINDS} kinds of item`);
      return { kind: 'chest', inventory: inv };
    }
    case 'burner': {
      const fuel = count(o.fuel, `${path}.fuel`);
      if (fuel > BURNER_MAX_FUEL) fail(`${path}.fuel`, `0..${BURNER_MAX_FUEL}`);
      return { kind: 'burner', fuel, burn: num(o.burn, `${path}.burn`) };
    }
    case 'battery': {
      const capacity = (PIECES.battery.power as { capacity: number }).capacity;
      const charge = num(o.charge, `${path}.charge`);
      if (charge < 0 || charge > capacity) fail(`${path}.charge`, `0..${capacity}`);
      return { kind: 'battery', charge };
    }
    case 'plot': {
      const crop = o.crop === null ? null : item(o.crop, `${path}.crop`);
      if (crop !== null && !canPlant(crop)) fail(`${path}.crop`, 'a plantable item or null');
      return { kind: 'plot', crop, t: num(o.t, `${path}.t`) };
    }
    case 'portal': {
      if (typeof o.tag !== 'string' || o.tag.length > PORTAL_TAG_MAX) fail(`${path}.tag`, `a string of at most ${PORTAL_TAG_MAX} characters`);
      return { kind: 'portal', tag: o.tag };
    }
    case 'sled': {
      // Hover sleds from before the rover had no cargo hold.
      const cargo = o.cargo === undefined ? {} : inventory(o.cargo, `${path}.cargo`);
      if (Object.keys(cargo).length > ROVER_CARGO_KINDS) fail(`${path}.cargo`, `at most ${ROVER_CARGO_KINDS} kinds of item`);
      return { kind: 'sled', heading: num(o.heading, `${path}.heading`), cargo };
    }
    case 'drill': {
      const node = o.node === null ? null : o.node;
      if (node !== null && (typeof node !== 'string' || !(node in NODE_DEFS))) fail(`${path}.node`, 'a deposit kind or null');
      const hopper = inventory(o.hopper, `${path}.hopper`);
      return { kind: 'drill', node: node as NodeKind | null, hopper, t: num(o.t, `${path}.t`) };
    }
    case 'fabqueue': {
      const queue = arr(o.queue, `${path}.queue`).map((r, i) => {
        if (typeof r !== 'string' || !RECIPES.some((x) => x.id === r) || !canQueue(r)) fail(`${path}.queue[${i}]`, 'a queueable recipe');
        return r;
      });
      if (queue.length > FAB_QUEUE_MAX) fail(`${path}.queue`, `at most ${FAB_QUEUE_MAX} recipes`);
      return { kind: 'fabqueue', queue, t: num(o.t, `${path}.t`), output: inventory(o.output, `${path}.output`) };
    }
    case 'reclaimer': {
      const radius = num(o.radius, `${path}.radius`);
      if (radius < 0 || radius > RECLAIM_MAX_RADIUS) fail(`${path}.radius`, `0..${RECLAIM_MAX_RADIUS}`);
      return { kind: 'reclaimer', radius };
    }
    case 'beacon': {
      if (typeof o.tag !== 'string' || o.tag.length > PORTAL_TAG_MAX) fail(`${path}.tag`, `a string of at most ${PORTAL_TAG_MAX} characters`);
      return { kind: 'beacon', tag: o.tag };
    }
    default:
      return fail(path, 'absent for this piece');
  }
}

function point(v: unknown, path: string): { x: number; z: number } {
  const o = obj(v, path);
  return { x: num(o.x, `${path}.x`), z: num(o.z, `${path}.z`) };
}

function playerY(v: unknown): number | null {
  const y = obj(v, 'player').y;
  return y === null ? null : num(y, 'player.y');
}

function bossList(v: unknown): BossId[] {
  return arr(v, 'bossesDefeated').map((b, i) => {
    if (!BOSS_IDS.includes(b as BossId)) fail(`bossesDefeated[${i}]`, `one of ${BOSS_IDS.join(', ')}`);
    return b as BossId;
  });
}

function foodList(v: unknown): ActiveFood[] {
  const foods = arr(v, 'foods').map((f, i): ActiveFood => {
    const o = obj(f, `foods[${i}]`);
    if (typeof o.item !== 'string' || !(o.item in FOODS)) fail(`foods[${i}].item`, 'a known food');
    const it = o.item as FoodItem;
    const remaining = num(o.remaining, `foods[${i}].remaining`);
    if (remaining <= 0 || remaining > FOODS[it].duration) fail(`foods[${i}].remaining`, `in (0, ${FOODS[it].duration}]`);
    return { item: it, remaining };
  });
  if (foods.length > MAX_FOODS) fail('foods', `at most ${MAX_FOODS} meals`);
  return foods;
}

function classicExploredMap(v: unknown): string {
  if (typeof v !== 'string') fail('explored', 'a string');
  try {
    return classicExplored(v);
  } catch (err) {
    return fail('explored', `a valid map (${(err as Error).message})`);
  }
}

function explored(v: unknown): string {
  if (typeof v !== 'string') fail('explored', 'a string');
  try {
    decodeExplored(v);
  } catch (err) {
    fail('explored', `a valid map (${(err as Error).message})`);
  }
  return v;
}

function statsOf(v: unknown): Stats {
  const s = obj(v, 'stats');
  return { deaths: count(s.deaths, 'stats.deaths'), kills: count(s.kills, 'stats.kills'), crafted: count(s.crafted, 'stats.crafted') };
}

function idList(v: unknown, path: string): number[] {
  return arr(v, path).map((x, i) => count(x, `${path}[${i}]`));
}

function worldState(v: unknown): WorldState {
  const o = obj(v, 'world');
  const revealed = arr(o.revealed, 'world.revealed').map((b, i) => {
    if (!BOSS_IDS.includes(b as BossId)) fail(`world.revealed[${i}]`, `one of ${BOSS_IDS.join(', ')}`);
    return b as BossId;
  });
  const depleted = arr(o.depleted, 'world.depleted').map((d, i): [number, number] => {
    const pair = arr(d, `world.depleted[${i}]`);
    if (pair.length !== 2) fail(`world.depleted[${i}]`, '[node index, regrow time]');
    return [count(pair[0], `world.depleted[${i}][0]`), num(pair[1], `world.depleted[${i}][1]`)];
  });
  const base = { revealed, looted: idList(o.looted, 'world.looted'), nests: idList(o.nests, 'world.nests'), vaults: idList(o.vaults, 'world.vaults') };
  const dungeonChests = arr(o.dungeonChests, 'world.dungeonChests').map((k, i) => {
    if (typeof k !== 'string' || !/^\d+:\d+$/.test(k)) fail(`world.dungeonChests[${i}]`, '"poiId:room"');
    return k;
  });
  // v6 saves from before meteor showers have none.
  const meteorites = o.meteorites === undefined ? [] : arr(o.meteorites, 'world.meteorites').map((m, i): Meteorite => {
    const mo = obj(m, `world.meteorites[${i}]`);
    const hp = num(mo.hp, `world.meteorites[${i}].hp`);
    if (hp <= 0 || hp > METEORITE_HP) fail(`world.meteorites[${i}].hp`, `in (0, ${METEORITE_HP}]`);
    return { id: count(mo.id, `world.meteorites[${i}].id`), ...point(mo, `world.meteorites[${i}]`), hp };
  });
  // v6 saves from before the shuttle have it still wrecked.
  if (o.shuttleRepaired !== undefined && typeof o.shuttleRepaired !== 'boolean') fail('world.shuttleRepaired', 'a boolean');
  return { ...base, depleted, dungeonChests, cleared: idList(o.cleared, 'world.cleared'), meteorites, shuttleRepaired: o.shuttleRepaired === true };
}

function tamedList(v: unknown): TamedAnimal[] {
  return arr(v, 'tamed').map((t, i) => {
    const o = obj(t, `tamed[${i}]`);
    const stars = count(o.stars, `tamed[${i}].stars`);
    if (stars > MAX_STARS) fail(`tamed[${i}].stars`, `0..${MAX_STARS}`);
    const kind = o.kind === undefined ? 'drifter' : o.kind;
    if (typeof kind !== 'string' || !(kind in CREATURES) || !CREATURES[kind as CreatureKind].tame) fail(`tamed[${i}].kind`, 'a tameable creature');
    if (o.saddled !== undefined && typeof o.saddled !== 'boolean') fail(`tamed[${i}].saddled`, 'a boolean');
    return { kind: kind as CreatureKind, ...point(o, `tamed[${i}]`), saddled: o.saddled === true, stars, fed: num(o.fed, `tamed[${i}].fed`) };
  });
}

function pinList(v: unknown): MapPin[] {
  const pins = arr(v, 'pins').map((p, i) => {
    const o = obj(p, `pins[${i}]`);
    if (typeof o.label !== 'string' || o.label.length > PIN_LABEL_MAX) fail(`pins[${i}].label`, `a string of at most ${PIN_LABEL_MAX} characters`);
    return { ...point(o, `pins[${i}]`), label: o.label };
  });
  if (pins.length > MAX_PINS) fail('pins', `at most ${MAX_PINS} pins`);
  return pins;
}

const TIMED_IDS: TimedStatus[] = ['morale', 'poisoned', 'wet', 'antitox'];

function timedStatuses(v: unknown): Timed {
  const out: Timed = {};
  for (const [k, val] of Object.entries(obj(v, 'statuses'))) {
    if (!TIMED_IDS.includes(k as TimedStatus)) fail(`statuses.${k}`, `one of ${TIMED_IDS.join(', ')}`);
    const n = num(val, `statuses.${k}`);
    if (n < 0) fail(`statuses.${k}`, 'non-negative');
    out[k as TimedStatus] = n;
  }
  return out;
}

const NEW_WORLD: WorldState = { revealed: [], looted: [], nests: [], vaults: [], depleted: [], dungeonChests: [], cleared: [], meteorites: [], shuttleRepaired: false };

/** Fresh-world defaults for everything v4 tracks that older saves don't. */
export function emptyExtras(): Pick<SaveData, 'world' | 'tamed' | 'pins' | 'hints' | 'statuses' | 'spawn' | 'terrain' | 'pilot' | 'bench'> {
  return { world: { ...NEW_WORLD }, tamed: [], pins: [], hints: [], statuses: {}, spawn: null, terrain: { d: [], p: [] }, pilot: 'Pilot', bench: [] };
}

function pilotName(v: unknown, path: string): string {
  if (typeof v !== 'string' || v.trim().length === 0 || v.length > 24) fail(path, 'a name of 1..24 characters');
  return v;
}

function terrainEdits(v: unknown): SavedEdits {
  const o = obj(v, 'terrain');
  const saved = { d: arr(o.d, 'terrain.d') as number[], p: arr(o.p, 'terrain.p') as number[] };
  // Throws with the offending entry if anything is malformed.
  decodeEdits(saved);
  return saved;
}

// ---------- landing on a new world (saves before v5) ----------

/** v1/v2 tools, mapped to the closest current gear. */
const OLD_TOOLS: Record<string, GearInstance['id']> = {
  multitool: 'multitool',
  ferrite_drill: 'mandible_pick',
  plasma_cutter: 'duralloy_axe',
  crystal_lance: 'crystal_lance',
};

function oldProgress(v: unknown): Progress {
  const p = obj(v, 'progress');
  const tools = arr(p.tools, 'progress.tools').map((t, i) => {
    if (typeof t !== 'string' || !(t in OLD_TOOLS)) fail(`progress.tools[${i}]`, `one of ${Object.keys(OLD_TOOLS).join(', ')}`);
    return t;
  });
  if (typeof p.equipped !== 'string' || !tools.includes(p.equipped)) fail('progress.equipped', 'an owned tool');
  const gear = tools.map((t, i): GearInstance => ({ uid: i + 1, id: OLD_TOOLS[t], quality: 1, durability: maxDurability(GEAR[OLD_TOOLS[t]], 1) }));
  const o2Tanks = count(p.o2Tanks, 'progress.o2Tanks');
  if (o2Tanks > MAX_O2_TANKS) fail('progress.o2Tanks', `0..${MAX_O2_TANKS}`);
  const base = { inventory: inventory(p.inventory, 'progress.inventory'), gear, equipped: { hand: tools.indexOf(p.equipped) + 1 }, o2Tanks, nextUid: gear.length + 1 };
  return { ...base, modules: [], research: grandfathered(base) };
}

/** Pieces that no longer exist, with what they cost to build. */
const RETIRED_PIECES: Record<string, Cost> = {
  torch: { sporewood: 1, resin: 1 },
  brazier: { ferrite_bar: 2, carbon: 2 },
};

/** What fuel each old fuelled station held. */
const OLD_FUEL: Record<string, Item> = { smelter: 'sporewood', furnace: 'carbon', heater: 'biomass' };

/** Items held in an old piece's state, read leniently by field: crates, machine queues and output, fuel, stove food, ammo, crops. */
function oldContents(v: unknown, path: string): Inventory {
  if (v === undefined) return {};
  const o = obj(v, path);
  let inv: Inventory = {};
  const put = (it: Item, n: number) => {
    if (n > 0) inv = merge(inv, { [it]: n });
  };
  if (o.inventory !== undefined) inv = merge(inv, inventory(o.inventory, `${path}.inventory`));
  if (o.output !== undefined) inv = merge(inv, inventory(o.output, `${path}.output`));
  if (o.ammo !== undefined) inv = merge(inv, inventory(o.ammo, `${path}.ammo`));
  if (o.queue !== undefined) arr(o.queue, `${path}.queue`).forEach((q, i) => put(item(q, `${path}.queue[${i}]`), 1));
  if (o.slots !== undefined) arr(o.slots, `${path}.slots`).forEach((c, i) => put(item(obj(c, `${path}.slots[${i}]`).item, `${path}.slots[${i}].item`), 1));
  if (typeof o.crop === 'string') put(item(o.crop, `${path}.crop`), 1);
  const fuel = typeof o.kind === 'string' ? OLD_FUEL[o.kind] : undefined;
  if (fuel && o.fuel !== undefined) put(fuel, count(o.fuel, `${path}.fuel`));
  return inv;
}

/**
 * Worlds change under old saves, and you land on a new one. v5 brought power and sealed habitats, which
 * older bases weren't built for; v8 laid the moon out in regions, so a v5–v7 world's ground no longer
 * matches its base. The character comes along (gear, inventory, skills, stats, and research and knowledge
 * from v6 on); the old base's build costs and contents and any death caches wait in one salvage crate beside
 * the pod. Companions, pins and the map stay behind.
 */
function landOnNewWorld(root: Record<string, unknown>, version: 1 | 2 | 3 | 4 | 5 | 6 | 7): SaveData {
  const legacy = version === 1 || version === 2;
  const carried = legacy ? oldProgress(root.progress) : progress(root.progress, version === 6 || version === 7 ? version : 5);
  let salvage: Inventory = {};
  arr(root.pieces, 'pieces').forEach((p, i) => {
    if (version >= 5) {
      // Pieces from v5 on are today's pieces: read them in full, then refund them.
      const piece = placed(p, `pieces[${i}]`);
      const state = pieceState((p as Record<string, unknown>).state, `pieces[${i}].state`, piece.kind);
      salvage = merge(merge(salvage, PIECES[piece.kind].cost), stateContents(state));
      return;
    }
    const o = obj(p, `pieces[${i}]`);
    if (typeof o.kind !== 'string') fail(`pieces[${i}].kind`, 'a piece name');
    const cost = o.kind in PIECES ? PIECES[o.kind as PieceKind].cost : RETIRED_PIECES[o.kind];
    if (!cost) fail(`pieces[${i}].kind`, 'a known piece');
    salvage = merge(merge(salvage, cost), oldContents(o.state, `pieces[${i}].state`));
  });
  let nextUid = carried.nextUid;
  const gear: GearInstance[] = [];
  arr(root.caches ?? [], 'caches').forEach((c, i) => {
    const o = obj(c, `caches[${i}]`);
    salvage = merge(salvage, inventory(o.inventory, `caches[${i}].inventory`));
    // Gear in caches gets fresh uids after the carried ones.
    if (o.gear !== undefined) for (const g of gearList(o.gear, `caches[${i}].gear`)) gear.push({ ...g, uid: nextUid++ });
  });
  const hasSalvage = Object.keys(salvage).length > 0 || gear.length > 0;
  return {
    version: SAVE_VERSION,
    // A new world, but still derived from the old one.
    seed: (Math.abs(Math.floor(num(root.seed, 'seed'))) * 7919 + 104729) % 1_000_000_007,
    player: { x: 0, y: null, z: SPAWN_Z },
    progress: { ...carried, nextUid },
    skills: legacy ? newSkills() : skills(root.skills),
    pieces: [],
    time: NEW_WORLD_TIME,
    bossesDefeated: [],
    caches: hasSalvage ? [{ id: 1, ...SALVAGE_SPOT, inventory: salvage, gear, equipped: {} }] : [],
    foods: [],
    explored: '',
    stats: version === 1 ? { deaths: 0, kills: 0, crafted: 0 } : statsOf(root.stats),
    ...emptyExtras(),
  };
}

/** Moves each stored value from its old key to its new one. An existing value under the new key wins, and the old one is left alone. */
export function renameKeys(storage: Pick<Storage, 'getItem' | 'setItem' | 'removeItem'>, renames: ReadonlyArray<readonly [string, string]>): void {
  for (const [from, to] of renames) {
    const value = storage.getItem(from);
    if (value === null || storage.getItem(to) !== null) continue;
    storage.setItem(to, value);
    storage.removeItem(from);
  }
}

// ---------- v9: gear lines, one meal, no fermenter ----------

/** Brewing items retired in v9, and what each comes back as. */
const RETIRED_ITEMS: Record<string, Inventory> = {
  healing_tonic: { medkit: 1 },
  greater_tonic: { medkit: 2 },
  base_healing: { medkit: 3 },
  base_greater: { medkit: 6 },
  base_vigor: { vigor_tonic: 3 },
  base_frost: { frost_ward: 3 },
  base_antitox: { antitox: 3 },
  base_burden: { burden_tonic: 3 },
};
const FERMENTER_COST: Inventory = { sporewood: 8, resin: 4, ferrite_bar: 2 };

/** An inventory-shaped value with retired items swapped for what they became; anything else is left for the parser to judge. */
function swapRetiredItems(v: unknown): unknown {
  if (typeof v !== 'object' || v === null || Array.isArray(v)) return v;
  const out: Record<string, unknown> = {};
  for (const [k, n] of Object.entries(v)) {
    const into = RETIRED_ITEMS[k];
    if (!into || typeof n !== 'number') {
      out[k] = typeof out[k] === 'number' && typeof n === 'number' ? (out[k] as number) + n : n;
      continue;
    }
    for (const [it, per] of Object.entries(into)) out[it] = ((out[it] as number | undefined) ?? 0) + n * (per as number);
  }
  return out;
}

/** Line gear lost its quality levels in v9: it comes back at quality 1, durability kept within the new maximum. */
function flattenLineGear(v: unknown): unknown {
  if (!Array.isArray(v)) return v;
  return v.map((g) => {
    if (typeof g !== 'object' || g === null) return g;
    const o = g as Record<string, unknown>;
    const id = typeof o.id === 'string' ? (RETIRED_GEAR[o.id] ?? o.id) : null;
    if (id === null || !isGear(id) || GEAR[id].maxQuality !== 1 || o.quality === 1) return g;
    const max = maxDurability(GEAR[id], 1);
    return { ...o, quality: 1, durability: typeof o.durability === 'number' ? Math.min(o.durability, max) : o.durability };
  });
}

/**
 * Bring a v1–v8 save up to v9's items and gear before it is read: retired brews become what they made,
 * fermenters are dismantled into your inventory with what they held, line gear loses its quality levels,
 * and of several meals only the most filling stays.
 */
function toV9(root: Record<string, unknown>): Record<string, unknown> {
  const out = { ...root };
  let refund: Inventory = {};
  if (Array.isArray(root.pieces)) {
    out.pieces = root.pieces.flatMap((p) => {
      if (typeof p !== 'object' || p === null) return [p];
      const o = p as Record<string, unknown>;
      if (o.kind === 'fermenter') {
        const s = (o.state ?? {}) as Record<string, unknown>;
        const queued = Array.isArray(s.queue) ? s.queue.filter((q): q is string => typeof q === 'string') : [];
        const held = swapRetiredItems({ ...(s.output as Record<string, unknown> ?? {}), ...Object.fromEntries(queued.map((q) => [q, queued.filter((x) => x === q).length])) });
        refund = merge(refund, merge(FERMENTER_COST, inventory(held, 'pieces[fermenter]')));
        return [];
      }
      const s = o.state as Record<string, unknown> | undefined;
      if (!s || typeof s !== 'object') return [p];
      const state = { ...s };
      for (const field of ['inventory', 'cargo', 'output', 'hopper', 'ammo']) if (field in state) state[field] = swapRetiredItems(state[field]);
      return [{ ...o, state }];
    });
  }
  if (typeof root.progress === 'object' && root.progress !== null) {
    const p = root.progress as Record<string, unknown>;
    const inv = swapRetiredItems(p.inventory);
    out.progress = { ...p, inventory: typeof inv === 'object' && inv !== null ? merge(inv as Inventory, refund) : inv, gear: flattenLineGear(p.gear) };
  }
  if (Array.isArray(root.caches)) {
    out.caches = root.caches.map((c) => (typeof c === 'object' && c !== null ? { ...c, inventory: swapRetiredItems((c as Record<string, unknown>).inventory), gear: flattenLineGear((c as Record<string, unknown>).gear) } : c));
  }
  if (Array.isArray(root.foods) && root.foods.length > MAX_FOODS) {
    const filling = (f: unknown) => {
      const it = (f as { item?: unknown }).item;
      return typeof it === 'string' && it in FOODS ? FOODS[it as FoodItem].health + FOODS[it as FoodItem].stamina : -1;
    };
    out.foods = [...root.foods].sort((a, b) => filling(b) - filling(a)).slice(0, MAX_FOODS);
  }
  return out;
}

export function parseSave(json: string): SaveData {
  const parsed = obj(JSON.parse(json), 'save');
  const root = typeof parsed.version === 'number' && parsed.version < SAVE_VERSION ? toV9(parsed) : parsed;
  const version = root.version;
  if (version === 1 || version === 2 || version === 3 || version === 4 || version === 5 || version === 6 || version === 7) return landOnNewWorld(root, version);
  // v8 is v9 before gear lines and single meals; toV9 has brought it up. v8 and v9 kept terrain edits and
  // the explored map on the classic grids; v10's grids are wide enough for wide worlds.
  if (version !== 8 && version !== 9 && version !== SAVE_VERSION) fail('version', `1 to ${SAVE_VERSION}`);
  const classicGrids = version === 8 || version === 9;

  const pieces = arr(root.pieces, 'pieces').map((p, i): SavedPiece => {
    const piece = placed(p, `pieces[${i}]`);
    const o = p as Record<string, unknown>;
    const hp = num(o.hp, `pieces[${i}].hp`);
    if (hp <= 0 || hp > PIECES[piece.kind].maxHp) fail(`pieces[${i}].hp`, `in 1..${PIECES[piece.kind].maxHp}`);
    const y = o.y === null ? null : num(o.y, `pieces[${i}].y`);
    const state = pieceState(o.state, `pieces[${i}].state`, piece.kind);
    if (o.open !== undefined && (o.open !== true || shapeOf(piece.kind) !== 'door')) fail(`pieces[${i}].open`, 'true on a door, or absent');
    return { ...piece, hp, y, ...(state ? { state } : {}), ...(o.open === true ? { open: true as const } : {}) };
  });

  const caches = arr(root.caches, 'caches').map((c, i): DeathCache => {
    const o = obj(c, `caches[${i}]`);
    const gear = gearList(o.gear, `caches[${i}].gear`);
    return {
      id: count(o.id, `caches[${i}].id`),
      ...point(o, `caches[${i}]`),
      inventory: inventory(o.inventory, `caches[${i}].inventory`),
      gear,
      equipped: equippedMap(o.equipped, `caches[${i}].equipped`, gear),
    };
  });

  return {
    version: SAVE_VERSION,
    seed: num(root.seed, 'seed'),
    player: { ...point(root.player, 'player'), y: playerY(root.player) },
    progress: progress(root.progress, 7),
    skills: skills(root.skills),
    pieces,
    time: num(root.time, 'time'),
    bossesDefeated: bossList(root.bossesDefeated),
    caches,
    foods: foodList(root.foods),
    explored: classicGrids ? classicExploredMap(root.explored) : explored(root.explored),
    stats: statsOf(root.stats),
    world: worldState(root.world),
    tamed: tamedList(root.tamed),
    pins: pinList(root.pins),
    hints: arr(root.hints, 'hints').map((h, i) => {
      if (typeof h !== 'string') fail(`hints[${i}]`, 'a string');
      return h;
    }),
    statuses: timedStatuses(root.statuses),
    spawn: root.spawn === null ? null : point(root.spawn, 'spawn'),
    terrain: classicGrids ? shiftClassicEdits(terrainEdits(root.terrain)) : terrainEdits(root.terrain),
    // Saves from before pilots have one, unnamed.
    pilot: root.pilot === undefined ? 'Pilot' : pilotName(root.pilot, 'pilot'),
    bench: root.bench === undefined ? [] : benchList(root),
  };
}

/** Benched pilots, each checked like the playing one by reading the save as if they were playing. */
function benchList(root: Record<string, unknown>): BenchedPilot[] {
  const list = arr(root.bench, 'bench');
  if (list.length > MAX_PILOTS - 1) fail('bench', `at most ${MAX_PILOTS - 1} pilots`);
  return list.map((b, i) => {
    const o = obj(b, `bench[${i}]`);
    let asPlaying: SaveData;
    try {
      const fields = Object.fromEntries([...CHARACTER_FIELDS, 'player'].map((k) => [k, o[k]]));
      asPlaying = parseSave(JSON.stringify({ ...root, ...fields, bench: [], pilot: undefined }));
    } catch (err) {
      throw new Error((err as Error).message.replace(/^Invalid save: /, `Invalid save: bench[${i}].`));
    }
    return { ...benched(asPlaying), name: pilotName(o.name, `bench[${i}].name`) };
  });
}

function benched(save: SaveData): Omit<BenchedPilot, 'name'> {
  const out = { player: save.player } as Omit<BenchedPilot, 'name'>;
  for (const k of CHARACTER_FIELDS) (out as Record<string, unknown>)[k] = save[k];
  return out;
}

/** Play as benched pilot `index`; whoever was playing takes their place on the bench. */
export function switchPilot(save: SaveData, index: number): SaveData {
  const next = save.bench[index];
  if (!next) throw new Error(`No benched pilot ${index} in this world (${save.bench.length} benched)`);
  const bench = save.bench.map((b, i) => (i === index ? { ...benched(save), name: save.pilot } : b));
  const { name, ...character } = next;
  return { ...save, ...character, pilot: name, bench };
}

/** A new pilot, `name`, with the character from `fresh` (a new save), at the pod; the one playing is benched. */
export function addPilot(save: SaveData, name: string, fresh: SaveData): SaveData {
  if (save.bench.length >= MAX_PILOTS - 1) throw new Error(`This world already has ${MAX_PILOTS} pilots`);
  return { ...save, ...benched(fresh), pilot: pilotName(name, 'name'), spawn: null, bench: [...save.bench, { ...benched(save), name: save.pilot }] };
}

/** What a co-op guest brings into the host's world and takes home again; everything else is the world's. */
const CHARACTER_FIELDS = ['progress', 'skills', 'foods', 'statuses', 'stats', 'hints'] as const;

/** The save a guest plays: the host's world, the guest's character, standing at `at`. */
export function joinWorld(world: SaveData, character: SaveData, at: { x: number; y: number; z: number }): SaveData {
  // Tamed animals are the host's to run; the guest sees them like any other creature.
  const joined: SaveData = { ...world, player: { ...at }, spawn: null, tamed: [], pilot: character.pilot, bench: [] };
  for (const k of CHARACTER_FIELDS) (joined as unknown as Record<string, unknown>)[k] = character[k];
  return joined;
}

/** The guest's own slot with the character as it is now, after playing in someone else's world. */
export function keepCharacter(slot: SaveData, played: SaveData): SaveData {
  const kept: SaveData = { ...slot };
  for (const k of CHARACTER_FIELDS) (kept as unknown as Record<string, unknown>)[k] = played[k];
  return kept;
}
