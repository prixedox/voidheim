// Deterministic terrain + biome layout. Pure: no three.js, no DOM.
//
// Biomes are rings around the crash site (Valheim's "harder further out"), with borders warped by noise.
// Frost Peaks are altitude-based: any mountain above FROST_LINE outside the plains.

/** Half the side of the square the terrain mesh and map cover. */
export const WORLD_HALF = 460;
/** Quads per side of the base terrain mesh; terrain edits align to this grid. */
export const TERRAIN_SEGMENTS = 288;
/** Beyond this radius the void storm tears at you and pushes you back. */
export const WORLD_RADIUS = 420;
export const PLAINS_RADIUS = 130;
export const FOREST_RADIUS = 230;
export const MARSH_RADIUS = 320;
/** Kept for v1 code paths: the wastes start where the marsh ends. */
export const WASTES_RADIUS = MARSH_RADIUS;
export const FROST_LINE = 24;
/** Surface of the marsh's acid pools. */
export const ACID_LEVEL = -1.2;
/** Crash site is flattened so the player starts on level ground. */
const CRASH_FLAT_RADIUS = 12;

export type Biome = 'plains' | 'forest' | 'marsh' | 'frost' | 'wastes' | 'edge';

export const BIOME_NAMES: Record<Biome, string> = {
  plains: 'Drift Plains',
  forest: 'Spore Forest',
  marsh: 'Acid Marsh',
  frost: 'Frost Peaks',
  wastes: 'Shard Wastes',
  edge: 'Void Storm',
};

function hash2(ix: number, iz: number, seed: number): number {
  let h = Math.imul(ix, 374761393) ^ Math.imul(iz, 668265263) ^ Math.imul(seed, 1442695041);
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  h ^= h >>> 16;
  return (h >>> 0) / 4294967296;
}

function valueNoise(x: number, z: number, seed: number): number {
  const ix = Math.floor(x);
  const iz = Math.floor(z);
  const fx = x - ix;
  const fz = z - iz;
  const sx = fx * fx * (3 - 2 * fx);
  const sz = fz * fz * (3 - 2 * fz);
  const a = hash2(ix, iz, seed);
  const b = hash2(ix + 1, iz, seed);
  const c = hash2(ix, iz + 1, seed);
  const d = hash2(ix + 1, iz + 1, seed);
  return a + (b - a) * sx + (c - a) * sz + (a - b - c + d) * sx * sz;
}

/** Fractal noise in roughly [-1, 1]. */
export function fbm(x: number, z: number, seed: number, octaves = 4): number {
  let sum = 0;
  let amp = 1;
  let freq = 1;
  let norm = 0;
  for (let o = 0; o < octaves; o++) {
    sum += (valueNoise(x * freq, z * freq, seed + o * 101) * 2 - 1) * amp;
    norm += amp;
    amp *= 0.5;
    freq *= 2.1;
  }
  return sum / norm;
}

export function smoothstep(e0: number, e1: number, v: number): number {
  const t = Math.min(1, Math.max(0, (v - e0) / (e1 - e0)));
  return t * t * (3 - 2 * t);
}

/** Distance from the crash site with a noisy wobble, so ring borders aren't perfect circles. */
export function warpedRadius(seed: number, x: number, z: number): number {
  return Math.hypot(x, z) + fbm(x / 120, z / 120, seed + 501, 3) * 28;
}

/** 0..1 how mountainous this spot is. Mountains never rise in the plains. */
export function mountainMask(seed: number, x: number, z: number): number {
  const r = Math.hypot(x, z);
  return smoothstep(0.12, 0.5, fbm(x / 170, z / 170, seed + 33, 3)) * smoothstep(PLAINS_RADIUS + 20, PLAINS_RADIUS + 70, r);
}

export function terrainHeight(seed: number, x: number, z: number): number {
  const r = Math.hypot(x, z);
  const wr = warpedRadius(seed, x, z);
  const forest = smoothstep(PLAINS_RADIUS - 15, PLAINS_RADIUS + 15, wr);
  const marsh = smoothstep(FOREST_RADIUS - 15, FOREST_RADIUS + 15, wr) * (1 - smoothstep(MARSH_RADIUS - 15, MARSH_RADIUS + 15, wr));
  const wastes = smoothstep(MARSH_RADIUS - 15, MARSH_RADIUS + 15, wr);
  const amplitude = 7 + 5 * forest + 15 * wastes;
  let h = fbm(x / 55, z / 55, seed) * amplitude + fbm(x / 9, z / 9, seed + 7) * 0.6;
  // The marsh sinks to just around the acid line, leaving pools in the hollows.
  const bog = Math.max(fbm(x / 30, z / 30, seed + 71) * 3 - 1, ACID_LEVEL - 1.2);
  // Pools bottom out chest-deep so you wade rather than drown.
  h = h * (1 - marsh) + bog * marsh;
  const ridges = 1 - Math.abs(fbm(x / 60, z / 60, seed + 91, 3));
  h += mountainMask(seed, x, z) * (20 + 45 * ridges * ridges);
  const flatten = smoothstep(CRASH_FLAT_RADIUS, CRASH_FLAT_RADIUS * 2.5, r);
  return h * flatten;
}

export function biomeAt(seed: number, x: number, z: number, height = terrainHeight(seed, x, z)): Biome {
  const r = Math.hypot(x, z);
  if (r > WORLD_RADIUS) return 'edge';
  const wr = warpedRadius(seed, x, z);
  if (wr < PLAINS_RADIUS) return 'plains';
  if (height > FROST_LINE) return 'frost';
  if (wr < FOREST_RADIUS) return 'forest';
  if (wr < MARSH_RADIUS) return 'marsh';
  return 'wastes';
}

/** True where a marsh hollow is flooded with acid. */
export function inAcid(seed: number, x: number, z: number, height = terrainHeight(seed, x, z)): boolean {
  return height < ACID_LEVEL && biomeAt(seed, x, z, height) === 'marsh';
}
