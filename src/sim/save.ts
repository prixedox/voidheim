// Save format + validation. The JSON comes from localStorage, so treat it as untrusted.
import { isItem, type Inventory, type Item } from './items';
import { GEAR, isGear, maxDurability, SLOTS, type GearInstance, type Slot } from './gear';
import { MAX_O2_TANKS, type Progress } from './progress';
import { PIECES, shapeOf, type PieceKind, type PlacedPiece } from './build';
import { BOSS_IDS, type BossId } from './bosses';
import { FOODS, MAX_FOODS, type ActiveFood, type FoodItem } from './food';
import type { DeathCache } from './death';
import { decodeExplored } from './explore';
import { MAX_SKILL, newSkills, SKILL_IDS, type Skills } from './skills';
import { CREATURES, MAX_STARS, type CreatureKind } from './creatures';
import type { Timed, TimedStatus } from './status';
import {
  canCook, canPlant, canProcess, CHEST_MAX_KINDS, HEATER_MAX_FUEL, PORTAL_TAG_MAX, PROCESSORS, STOVE_SLOTS, TURRET_AMMO, TURRET_MAX_AMMO, turretAmmo,
  type PieceState,
} from './stations';
import { decodeEdits, type SavedEdits } from './terraform';

export const SAVE_VERSION = 4;

/** `y` is the height the piece was built at; null for v1 pieces, which the game re-derives at ground level. */
/** `open` is set only on open doors. */
export type SavedPiece = PlacedPiece & { hp: number; y: number | null; state?: PieceState; open?: true };

export interface Stats {
  deaths: number;
  kills: number;
  crafted: number;
}

export interface WorldState {
  /** Bosses whose lair a Data Spire has revealed. */
  revealed: BossId[];
  /** POI ids whose crate was looted, nest destroyed, or vault opened. */
  looted: number[];
  nests: number[];
  vaults: number[];
  /** Bosses whose offering is paid but who are still alive: their altar summons them again for free. */
  summoned: BossId[];
  /** Depleted resource nodes as [node index, world time it regrows]. */
  depleted: [number, number][];
  /** Dungeon chests already opened, as "poiId:room". */
  dungeonChests: string[];
  /** Dungeon entrances whose miniboss is dead. */
  cleared: number[];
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
  /** Hint ids HUGIN-7 has already shown. */
  hints: string[];
  statuses: Timed;
  /** Respawn point set by sleeping in a bed; null means the crash pod. */
  spawn: { x: number; z: number } | null;
  /** Dug, raised, levelled and paved ground (see terraform.ts). */
  terrain: SavedEdits;
}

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

function gearInstance(v: unknown, path: string): GearInstance {
  const o = obj(v, path);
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

function progress(v: unknown): Progress {
  const p = obj(v, 'progress');
  const gear = gearList(p.gear, 'progress.gear');
  const nextUid = count(p.nextUid, 'progress.nextUid');
  if (gear.some((g) => g.uid >= nextUid)) fail('progress.nextUid', 'greater than every gear uid');
  const o2Tanks = count(p.o2Tanks, 'progress.o2Tanks');
  if (o2Tanks > MAX_O2_TANKS) fail('progress.o2Tanks', `0..${MAX_O2_TANKS}`);
  return { inventory: inventory(p.inventory, 'progress.inventory'), gear, equipped: equippedMap(p.equipped, 'progress.equipped', gear), o2Tanks, nextUid };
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

function placed(v: unknown, path: string): PlacedPiece {
  const o = obj(v, path);
  if (typeof o.kind !== 'string' || !(o.kind in PIECES)) fail(`${path}.kind`, 'a known piece');
  const rot = num(o.rot, `${path}.rot`);
  if (![0, 1, 2, 3].includes(rot)) fail(`${path}.rot`, '0..3');
  return { kind: o.kind as PieceKind, x: num(o.x, `${path}.x`), z: num(o.z, `${path}.z`), rot };
}

const STATE_KIND: Partial<Record<PieceKind, PieceState['kind']>> = {
  smelter: 'smelter', kiln: 'kiln', blast_furnace: 'furnace', fermenter: 'fermenter',
  stove: 'stove', chest: 'chest', heater: 'heater', grow_plot: 'plot', portal: 'portal', sled: 'sled', turret: 'turret',
};

function pieceState(v: unknown, path: string, kind: PieceKind): PieceState | undefined {
  const expected = STATE_KIND[kind] ?? null;
  if (v === undefined) {
    if (expected) fail(path, `${expected} state`);
    return undefined;
  }
  const o = obj(v, path);
  if (o.kind !== expected) fail(`${path}.kind`, expected ?? 'absent for this piece');
  switch (expected) {
    case 'smelter':
    case 'kiln':
    case 'furnace':
    case 'fermenter': {
      const def = PROCESSORS[expected];
      let output = inventory(o.output, `${path}.output`);
      const queue: Item[] = [];
      arr(o.queue, `${path}.queue`).forEach((q, i) => {
        const it = item(q, `${path}.queue[${i}]`);
        // Before v3.2 smelters took argentite ore; it now needs a blast furnace, so hand it back via the output.
        if (expected === 'smelter' && it === 'argentite_ore') output = { ...output, argentite_ore: (output.argentite_ore ?? 0) + 1 };
        else if (!canProcess(expected, it)) fail(`${path}.queue[${i}]`, `something a ${def.name} processes`);
        else queue.push(it);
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
    case 'heater': {
      const fuel = count(o.fuel, `${path}.fuel`);
      if (fuel > HEATER_MAX_FUEL) fail(`${path}.fuel`, `0..${HEATER_MAX_FUEL}`);
      return { kind: 'heater', fuel, burn: num(o.burn, `${path}.burn`) };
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
    case 'sled':
      return { kind: 'sled', heading: num(o.heading, `${path}.heading`) };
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

function worldState(v: unknown, v3: boolean): WorldState {
  const o = obj(v, 'world');
  const revealed = arr(o.revealed, 'world.revealed').map((b, i) => {
    if (!BOSS_IDS.includes(b as BossId)) fail(`world.revealed[${i}]`, `one of ${BOSS_IDS.join(', ')}`);
    return b as BossId;
  });
  const summoned = arr(o.summoned, 'world.summoned').map((b, i) => {
    if (!BOSS_IDS.includes(b as BossId)) fail(`world.summoned[${i}]`, `one of ${BOSS_IDS.join(', ')}`);
    return b as BossId;
  });
  const depleted = arr(o.depleted, 'world.depleted').map((d, i): [number, number] => {
    const pair = arr(d, `world.depleted[${i}]`);
    if (pair.length !== 2) fail(`world.depleted[${i}]`, '[node index, regrow time]');
    return [count(pair[0], `world.depleted[${i}][0]`), num(pair[1], `world.depleted[${i}][1]`)];
  });
  const base = { revealed, looted: idList(o.looted, 'world.looted'), nests: idList(o.nests, 'world.nests'), vaults: idList(o.vaults, 'world.vaults'), summoned };
  // v3 worlds had vault salvage on the surface: node indices moved underground, so depletion restarts.
  if (v3) return { ...base, depleted: [], dungeonChests: [], cleared: [] };
  const dungeonChests = arr(o.dungeonChests, 'world.dungeonChests').map((k, i) => {
    if (typeof k !== 'string' || !/^\d+:\d+$/.test(k)) fail(`world.dungeonChests[${i}]`, '"poiId:room"');
    return k;
  });
  return { ...base, depleted, dungeonChests, cleared: idList(o.cleared, 'world.cleared') };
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

const TIMED_IDS: TimedStatus[] = ['rested', 'poisoned', 'wet', 'antitox'];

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

const NEW_WORLD: WorldState = { revealed: [], looted: [], nests: [], vaults: [], summoned: [], depleted: [], dungeonChests: [], cleared: [] };

/** Fresh-world defaults for everything v4 tracks that older saves don't. */
export function emptyExtras(): Pick<SaveData, 'world' | 'tamed' | 'pins' | 'hints' | 'statuses' | 'spawn' | 'terrain'> {
  return { world: { ...NEW_WORLD }, tamed: [], pins: [], hints: [], statuses: {}, spawn: null, terrain: { d: [], p: [] } };
}

function terrainEdits(v: unknown): SavedEdits {
  const o = obj(v, 'terrain');
  const saved = { d: arr(o.d, 'terrain.d') as number[], p: arr(o.p, 'terrain.p') as number[] };
  // Throws with the offending entry if anything is malformed.
  decodeEdits(saved);
  return saved;
}

// ---------- migration from v1 / v2 ----------

/** v1/v2 tools, mapped to the closest v3 gear. */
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
  return { inventory: inventory(p.inventory, 'progress.inventory'), gear, equipped: { hand: tools.indexOf(p.equipped) + 1 }, o2Tanks, nextUid: gear.length + 1 };
}

/** Old bases were laid out for the old terrain: rebuild them at ground level with full HP. */
function oldPieces(v: unknown): SavedPiece[] {
  return arr(v, 'pieces').map((p, i) => {
    const piece = placed(p, `pieces[${i}]`);
    return { ...piece, hp: PIECES[piece.kind].maxHp, y: null };
  });
}

function migrate(root: Record<string, unknown>): SaveData {
  // v1 had a single queen flag; v2 a list of two bosses. Beating the old final boss finishes the new ladder too.
  const queenDone = root.version === 1 ? root.queenDefeated === true : arr(root.bossesDefeated, 'bossesDefeated').includes('queen');
  const motherDone = root.version === 2 && arr(root.bossesDefeated, 'bossesDefeated').includes('brood_mother');
  const caches = root.version === 2
    ? arr(root.caches, 'caches').map((c, i): DeathCache => {
        const o = obj(c, `caches[${i}]`);
        return { id: count(o.id, `caches[${i}].id`), ...point(o, `caches[${i}]`), inventory: inventory(o.inventory, `caches[${i}].inventory`), gear: [], equipped: {} };
      })
    : [];
  return {
    version: SAVE_VERSION,
    seed: num(root.seed, 'seed'),
    player: { ...point(root.player, 'player'), y: null },
    progress: oldProgress(root.progress),
    skills: newSkills(),
    pieces: oldPieces(root.pieces),
    time: num(root.time, 'time'),
    bossesDefeated: queenDone ? [...BOSS_IDS] : motherDone ? ['brood_mother'] : [],
    caches,
    foods: root.version === 2 ? foodList(root.foods) : [],
    // The world is bigger now; old fog grids no longer line up.
    explored: '',
    stats: root.version === 2 ? statsOf(root.stats) : { deaths: 0, kills: 0, crafted: 0 },
    // A finished old game has seen every lair.
    ...emptyExtras(),
    world: { ...NEW_WORLD, revealed: queenDone ? [...BOSS_IDS] : [] },
  };
}

export function parseSave(json: string): SaveData {
  const root = obj(JSON.parse(json), 'save');
  if (root.version === 1) {
    if (typeof root.queenDefeated !== 'boolean') fail('queenDefeated', 'a boolean');
    return migrate(root);
  }
  if (root.version === 2) return migrate(root);
  // v3 is v4 without terrain edits.
  if (root.version !== 3 && root.version !== SAVE_VERSION) fail('version', `1, 2, 3 or ${SAVE_VERSION}`);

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
    progress: progress(root.progress),
    skills: skills(root.skills),
    pieces,
    time: num(root.time, 'time'),
    bossesDefeated: bossList(root.bossesDefeated),
    caches,
    foods: foodList(root.foods),
    explored: explored(root.explored),
    stats: statsOf(root.stats),
    world: worldState(root.world, root.version === 3),
    tamed: tamedList(root.tamed),
    pins: pinList(root.pins),
    hints: arr(root.hints, 'hints').map((h, i) => {
      if (typeof h !== 'string') fail(`hints[${i}]`, 'a string');
      return h;
    }),
    statuses: timedStatuses(root.statuses),
    spawn: root.spawn === null ? null : point(root.spawn, 'spawn'),
    terrain: root.version === 3 ? { d: [], p: [] } : terrainEdits(root.terrain),
  };
}
