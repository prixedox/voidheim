// Save format + validation. The JSON comes from localStorage, so treat it as untrusted.
import { ITEMS, MAX_O2_TANKS, TOOLS, type Inventory, type Item, type Progress, type ToolId } from './items';
import { PIECES, type PieceKind, type PlacedPiece } from './build';
import { BOSS_IDS, type BossId } from './bosses';
import { FOODS, type ActiveFood, type FoodItem } from './food';
import type { DeathCache } from './death';
import { decodeExplored } from './explore';

export const SAVE_VERSION = 2;

/** `y` is the height the piece was built at; null for v1 pieces, which the game re-derives at ground level. */
export type SavedPiece = PlacedPiece & { hp: number; y: number | null };

export interface Stats {
  deaths: number;
  kills: number;
  crafted: number;
}

export interface SaveData {
  version: typeof SAVE_VERSION;
  seed: number;
  /** `y` is feet height (which storey you stood on); null for v1 saves and new worlds. */
  player: { x: number; y: number | null; z: number };
  progress: Progress;
  pieces: SavedPiece[];
  /** Seconds since the world began; drives the day/night cycle. */
  time: number;
  bossesDefeated: BossId[];
  caches: DeathCache[];
  foods: ActiveFood[];
  /** Base64 fog-of-war grid (see explore.ts); '' means nothing explored. */
  explored: string;
  stats: Stats;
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

function toolId(v: unknown, path: string): ToolId {
  if (typeof v !== 'string' || !(v in TOOLS)) fail(path, `one of ${Object.keys(TOOLS).join(', ')}`);
  return v as ToolId;
}

function inventory(v: unknown, path: string): Inventory {
  const inv: Inventory = {};
  for (const [key, val] of Object.entries(obj(v, path))) {
    if (!(key in ITEMS)) fail(`${path}.${key}`, 'a known item');
    inv[key as Item] = count(val, `${path}.${key}`);
  }
  return inv;
}

function progress(v: unknown): Progress {
  const prog = obj(v, 'progress');
  const tools = arr(prog.tools, 'progress.tools').map((t, i) => toolId(t, `progress.tools[${i}]`));
  const equipped = toolId(prog.equipped, 'progress.equipped');
  if (!tools.includes(equipped)) fail('progress.equipped', 'an owned tool');
  const o2Tanks = count(prog.o2Tanks, 'progress.o2Tanks');
  if (o2Tanks > MAX_O2_TANKS) fail('progress.o2Tanks', `0..${MAX_O2_TANKS}`);
  return { inventory: inventory(prog.inventory, 'progress.inventory'), tools, equipped, o2Tanks };
}

function placed(v: unknown, path: string): PlacedPiece {
  const o = obj(v, path);
  if (typeof o.kind !== 'string' || !(o.kind in PIECES)) fail(`${path}.kind`, 'a known piece');
  const rot = num(o.rot, `${path}.rot`);
  if (![0, 1, 2, 3].includes(rot)) fail(`${path}.rot`, '0..3');
  return { kind: o.kind as PieceKind, x: num(o.x, `${path}.x`), z: num(o.z, `${path}.z`), rot };
}

function point(v: unknown, path: string): { x: number; z: number } {
  const o = obj(v, path);
  return { x: num(o.x, `${path}.x`), z: num(o.z, `${path}.z`) };
}

function playerY(v: unknown): number | null {
  const y = obj(v, 'player').y;
  return y === null ? null : num(y, 'player.y');
}

/** v1 (prototype) saves: no HP on pieces, a single queen flag, no caches/food/map/stats. */
function migrateV1(root: Record<string, unknown>): SaveData {
  if (typeof root.queenDefeated !== 'boolean') fail('queenDefeated', 'a boolean');
  return {
    version: SAVE_VERSION,
    seed: num(root.seed, 'seed'),
    player: { ...point(root.player, 'player'), y: null },
    progress: progress(root.progress),
    pieces: arr(root.pieces, 'pieces').map((p, i) => {
      const piece = placed(p, `pieces[${i}]`);
      return { ...piece, hp: PIECES[piece.kind].maxHp, y: null };
    }),
    time: num(root.time, 'time'),
    // The prototype had no Brood Mother; a v1 player who beat the queen has finished the game.
    bossesDefeated: root.queenDefeated ? ['brood_mother', 'queen'] : [],
    caches: [],
    foods: [],
    explored: '',
    stats: { deaths: 0, kills: 0, crafted: 0 },
  };
}

export function parseSave(json: string): SaveData {
  const root = obj(JSON.parse(json), 'save');
  if (root.version === 1) return migrateV1(root);
  if (root.version !== SAVE_VERSION) fail('version', `1 or ${SAVE_VERSION}`);

  const pieces = arr(root.pieces, 'pieces').map((p, i): SavedPiece => {
    const piece = placed(p, `pieces[${i}]`);
    const hp = num((p as Record<string, unknown>).hp, `pieces[${i}].hp`);
    if (hp <= 0 || hp > PIECES[piece.kind].maxHp) fail(`pieces[${i}].hp`, `in 1..${PIECES[piece.kind].maxHp}`);
    const rawY = (p as Record<string, unknown>).y;
    const y = rawY === null ? null : num(rawY, `pieces[${i}].y`);
    return { ...piece, hp, y };
  });

  const bossesDefeated = arr(root.bossesDefeated, 'bossesDefeated').map((b, i) => {
    if (!BOSS_IDS.includes(b as BossId)) fail(`bossesDefeated[${i}]`, `one of ${BOSS_IDS.join(', ')}`);
    return b as BossId;
  });

  const caches = arr(root.caches, 'caches').map((c, i): DeathCache => {
    const o = obj(c, `caches[${i}]`);
    return { id: count(o.id, `caches[${i}].id`), ...point(o, `caches[${i}]`), inventory: inventory(o.inventory, `caches[${i}].inventory`) };
  });

  const foods = arr(root.foods, 'foods').map((f, i): ActiveFood => {
    const o = obj(f, `foods[${i}]`);
    if (typeof o.item !== 'string' || !(o.item in FOODS)) fail(`foods[${i}].item`, 'a known food');
    const item = o.item as FoodItem;
    const remaining = num(o.remaining, `foods[${i}].remaining`);
    if (remaining <= 0 || remaining > FOODS[item].duration) fail(`foods[${i}].remaining`, `in (0, ${FOODS[item].duration}]`);
    return { item, remaining };
  });

  if (typeof root.explored !== 'string') fail('explored', 'a string');
  try {
    decodeExplored(root.explored);
  } catch (err) {
    fail('explored', `a valid map (${(err as Error).message})`);
  }

  const stats = obj(root.stats, 'stats');

  return {
    version: SAVE_VERSION,
    seed: num(root.seed, 'seed'),
    player: { ...point(root.player, 'player'), y: playerY(root.player) },
    progress: progress(root.progress),
    pieces,
    time: num(root.time, 'time'),
    bossesDefeated,
    caches,
    foods,
    explored: root.explored,
    stats: { deaths: count(stats.deaths, 'stats.deaths'), kills: count(stats.kills, 'stats.kills'), crafted: count(stats.crafted, 'stats.crafted') },
  };
}
