// Terrain modification: dig, raise, level and pave on a grid three times finer than the terrain mesh. Pure.
import { GRID_HALF } from './terrain';

/** Edit cells per terrain mesh quad, per side. */
export const EDIT_SUB = 3;
/** Edit grid spacing: a third of the first terrain mesh's 920/288 m quads, kept so saved edits still fit. */
export const EDIT_STEP = 920 / 864;
/** Edit cells per side of the grid. */
export const EDIT_CELLS = Math.round((GRID_HALF * 2) / EDIT_STEP);
/** Edit cells per side of a render chunk: 8 mesh quads, so chunk borders lie on mesh grid lines. */
export const CHUNK_CELLS = 8 * EDIT_SUB;
export const CHUNKS = EDIT_CELLS / CHUNK_CELLS;
export const MAX_DELTA = 4;
export const BRUSH_RADIUS = 1.8;
/** Width of the brush's soft rim; inside it the brush is full strength, which is what makes walls. */
const BRUSH_RIM = 0.5;
const STEP = 0.5;
/** Saved deltas are quantised to this many steps per metre. */
const QUANT = 20;
/** A climb steeper than this (rise over run) up edited ground is a wall. */
export const MAX_EDITED_CLIMB = 1.5;

export type TerraformMode = 'dig' | 'raise' | 'level' | 'pave';
export const TERRAFORM_MODES: TerraformMode[] = ['dig', 'raise', 'level', 'pave'];

export interface TerrainEdits {
  /** Height offset in metres per grid vertex, keyed by `vertexKey`. Zero entries are not stored. */
  delta: ReadonlyMap<number, number>;
  paved: ReadonlySet<number>;
}

export const NO_EDITS: TerrainEdits = { delta: new Map(), paved: new Set() };

const ROW = EDIT_CELLS + 1;
export const vertexKey = (ix: number, iz: number) => iz * ROW + ix;
const gridCoord = (ix: number) => -GRID_HALF + ix * EDIT_STEP;

function vertexDelta(e: TerrainEdits, ix: number, iz: number): number {
  return e.delta.get(vertexKey(ix, iz)) ?? 0;
}

/** Bilinear delta at a world point; zero off the grid. */
export function deltaAt(e: TerrainEdits, x: number, z: number): number {
  if (e.delta.size === 0) return 0;
  const gx = (x + GRID_HALF) / EDIT_STEP;
  const gz = (z + GRID_HALF) / EDIT_STEP;
  const ix = Math.floor(gx);
  const iz = Math.floor(gz);
  if (ix < 0 || iz < 0 || ix >= EDIT_CELLS || iz >= EDIT_CELLS) return 0;
  const fx = gx - ix;
  const fz = gz - iz;
  const a = vertexDelta(e, ix, iz) + (vertexDelta(e, ix + 1, iz) - vertexDelta(e, ix, iz)) * fx;
  const b = vertexDelta(e, ix, iz + 1) + (vertexDelta(e, ix + 1, iz + 1) - vertexDelta(e, ix, iz + 1)) * fx;
  return a + (b - a) * fz;
}

/** True if any of the four grid vertices around the point carries an edit. */
export function isEdited(e: TerrainEdits, x: number, z: number): boolean {
  if (e.delta.size === 0) return false;
  const ix = Math.floor((x + GRID_HALF) / EDIT_STEP);
  const iz = Math.floor((z + GRID_HALF) / EDIT_STEP);
  if (ix < 0 || iz < 0 || ix >= EDIT_CELLS || iz >= EDIT_CELLS) return false;
  return [0, 1].some((dx) => [0, 1].some((dz) => e.delta.has(vertexKey(ix + dx, iz + dz))));
}

export function isPaved(e: TerrainEdits, x: number, z: number): boolean {
  return e.paved.has(vertexKey(Math.round((x + GRID_HALF) / EDIT_STEP), Math.round((z + GRID_HALF) / EDIT_STEP)));
}

export interface BrushInput {
  mode: TerraformMode;
  x: number;
  z: number;
  /** Level mode: the absolute height to level toward (the ground under the player's feet). */
  target: number;
  /** Unedited terrain height. */
  base: (x: number, z: number) => number;
  /** Vertices where the brush does nothing (acid pools, the crash pod). */
  blocked: (x: number, z: number) => boolean;
}

export interface BrushResult {
  edits: TerrainEdits;
  /** Render chunks whose patch must be rebuilt. */
  chunks: number[];
  /** Vertices actually changed. */
  changed: number;
}

/** Chunk index of a vertex; vertices on a chunk border belong to both sides. */
export function chunksOfVertex(ix: number, iz: number): number[] {
  const cxs = new Set([Math.min(CHUNKS - 1, Math.floor(ix / CHUNK_CELLS)), Math.max(0, Math.ceil(ix / CHUNK_CELLS) - 1)]);
  const czs = new Set([Math.min(CHUNKS - 1, Math.floor(iz / CHUNK_CELLS)), Math.max(0, Math.ceil(iz / CHUNK_CELLS) - 1)]);
  const out: number[] = [];
  for (const cx of cxs) for (const cz of czs) out.push(cz * CHUNKS + cx);
  return out;
}

const smoothstep = (a: number, b: number, v: number) => {
  const t = Math.min(1, Math.max(0, (v - a) / (b - a)));
  return t * t * (3 - 2 * t);
};

export function applyBrush(e: TerrainEdits, input: BrushInput): BrushResult {
  const delta = new Map(e.delta);
  const paved = new Set(e.paved);
  const chunks = new Set<number>();
  let changed = 0;
  const r = Math.ceil(BRUSH_RADIUS / EDIT_STEP);
  const cx = Math.round((input.x + GRID_HALF) / EDIT_STEP);
  const cz = Math.round((input.z + GRID_HALF) / EDIT_STEP);
  for (let iz = cz - r; iz <= cz + r; iz++) {
    for (let ix = cx - r; ix <= cx + r; ix++) {
      if (ix < 0 || iz < 0 || ix > EDIT_CELLS || iz > EDIT_CELLS) continue;
      const vx = gridCoord(ix);
      const vz = gridCoord(iz);
      const d = Math.hypot(vx - input.x, vz - input.z);
      const w = 1 - smoothstep(BRUSH_RADIUS - BRUSH_RIM, BRUSH_RADIUS, d);
      if (w <= 0 || input.blocked(vx, vz)) continue;
      const key = vertexKey(ix, iz);
      if (input.mode === 'pave') {
        if (d > BRUSH_RADIUS - BRUSH_RIM || paved.has(key)) continue;
        paved.add(key);
      } else {
        const old = delta.get(key) ?? 0;
        const want = input.mode === 'dig' ? old - STEP * w : input.mode === 'raise' ? old + STEP * w : old + (input.target - input.base(vx, vz) - old) * w;
        const next = Math.round(Math.min(MAX_DELTA, Math.max(-MAX_DELTA, want)) * QUANT) / QUANT;
        if (next === old) continue;
        if (next === 0) delta.delete(key);
        else delta.set(key, next);
      }
      changed++;
      for (const c of chunksOfVertex(ix, iz)) chunks.add(c);
    }
  }
  return { edits: { delta, paved }, chunks: [...chunks], changed };
}

/** Chunks that hold any edit or paving: these render as patches. */
export function editedChunks(e: TerrainEdits): Set<number> {
  const out = new Set<number>();
  for (const key of [...e.delta.keys(), ...e.paved]) for (const c of chunksOfVertex(key % ROW, Math.floor(key / ROW))) out.add(c);
  return out;
}

/** Moving from `fromGround` to `toGround` over `run` metres climbs a wall someone dug or raised. */
export function blocksClimb(fromGround: number, toGround: number, run: number, edited: boolean): boolean {
  return edited && run > 1e-6 && (toGround - fromGround) / run > MAX_EDITED_CLIMB;
}

export interface SavedEdits {
  /** Flat pairs: vertex key, delta × 20. */
  d: number[];
  /** Paved vertex keys. */
  p: number[];
}

export function encodeEdits(e: TerrainEdits): SavedEdits {
  const d: number[] = [];
  for (const [k, v] of e.delta) d.push(k, Math.round(v * QUANT));
  return { d, p: [...e.paved] };
}

export function decodeEdits(s: SavedEdits): TerrainEdits {
  const maxKey = ROW * ROW;
  const valid = (k: unknown): k is number => Number.isInteger(k) && (k as number) >= 0 && (k as number) < maxKey;
  if (!Array.isArray(s.d) || s.d.length % 2 !== 0 || !Array.isArray(s.p)) throw new Error('Terrain edits: expected {d: pairs, p: keys}');
  const delta = new Map<number, number>();
  for (let i = 0; i < s.d.length; i += 2) {
    const [k, q] = [s.d[i], s.d[i + 1]];
    if (!valid(k) || !Number.isInteger(q) || Math.abs(q) > MAX_DELTA * QUANT) throw new Error(`Terrain edits: bad entry ${k}=${q}`);
    if (q !== 0) delta.set(k, q / QUANT);
  }
  for (const k of s.p) if (!valid(k)) throw new Error(`Terrain edits: bad paved key ${k}`);
  return { delta, paved: new Set(s.p) };
}

/** Edit cells per side of the grid classic saves (v9 and before) were keyed on, from 460 m out. */
const CLASSIC_CELLS = 864;
/** How many cells further out the grid now starts. */
const CLASSIC_SHIFT = (EDIT_CELLS - CLASSIC_CELLS) / 2;

/** A v9 save's edits, keyed on the classic grid, moved onto today's grid (same ground, new keys). */
export function shiftClassicEdits(s: SavedEdits): SavedEdits {
  const move = (k: number) => {
    const ix = k % (CLASSIC_CELLS + 1);
    const iz = Math.floor(k / (CLASSIC_CELLS + 1));
    return vertexKey(ix + CLASSIC_SHIFT, iz + CLASSIC_SHIFT);
  };
  const d: number[] = [];
  for (let i = 0; i < s.d.length; i += 2) d.push(move(s.d[i]), s.d[i + 1]);
  return { d, p: s.p.map(move) };
}
