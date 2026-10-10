// Save format + validation. The JSON comes from localStorage, so treat it as untrusted.
import { ITEMS, MAX_O2_TANKS, TOOLS, type Inventory, type Item, type Progress, type ToolId } from './items';
import { PIECES, type PieceKind, type PlacedPiece } from './build';

export const SAVE_VERSION = 1;

export interface SaveData {
  version: typeof SAVE_VERSION;
  seed: number;
  player: { x: number; z: number };
  progress: Progress;
  pieces: PlacedPiece[];
  /** Seconds since the world began; drives the day/night cycle. */
  time: number;
  queenDefeated: boolean;
}

function fail(path: string, expected: string): never {
  throw new Error(`Invalid save: ${path} should be ${expected}`);
}

function num(v: unknown, path: string): number {
  if (typeof v !== 'number' || !Number.isFinite(v)) fail(path, 'a finite number');
  return v;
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

export function parseSave(json: string): SaveData {
  const root = obj(JSON.parse(json), 'save');
  if (root.version !== SAVE_VERSION) fail('version', String(SAVE_VERSION));

  const player = obj(root.player, 'player');
  const prog = obj(root.progress, 'progress');
  const invRaw = obj(prog.inventory, 'progress.inventory');
  const inventory: Inventory = {};
  for (const [key, val] of Object.entries(invRaw)) {
    if (!(key in ITEMS)) fail(`progress.inventory.${key}`, 'a known item');
    const qty = num(val, `progress.inventory.${key}`);
    if (qty < 0 || !Number.isInteger(qty)) fail(`progress.inventory.${key}`, 'a non-negative integer');
    inventory[key as Item] = qty;
  }
  const tools = arr(prog.tools, 'progress.tools').map((t, i) => toolId(t, `progress.tools[${i}]`));
  const equipped = toolId(prog.equipped, 'progress.equipped');
  if (!tools.includes(equipped)) fail('progress.equipped', 'an owned tool');
  const o2Tanks = num(prog.o2Tanks, 'progress.o2Tanks');
  if (o2Tanks < 0 || o2Tanks > MAX_O2_TANKS || !Number.isInteger(o2Tanks)) fail('progress.o2Tanks', `0..${MAX_O2_TANKS}`);

  const pieces = arr(root.pieces, 'pieces').map((p, i): PlacedPiece => {
    const o = obj(p, `pieces[${i}]`);
    if (typeof o.kind !== 'string' || !(o.kind in PIECES)) fail(`pieces[${i}].kind`, 'a known piece');
    const rot = num(o.rot, `pieces[${i}].rot`);
    if (![0, 1, 2, 3].includes(rot)) fail(`pieces[${i}].rot`, '0..3');
    return { kind: o.kind as PieceKind, x: num(o.x, `pieces[${i}].x`), z: num(o.z, `pieces[${i}].z`), rot };
  });

  if (typeof root.queenDefeated !== 'boolean') fail('queenDefeated', 'a boolean');

  return {
    version: SAVE_VERSION,
    seed: num(root.seed, 'seed'),
    player: { x: num(player.x, 'player.x'), z: num(player.z, 'player.z') },
    progress: { inventory, tools, equipped, o2Tanks },
    pieces,
    time: num(root.time, 'time'),
    queenDefeated: root.queenDefeated,
  };
}
