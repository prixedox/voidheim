// Deterministic terrain + zone layout. Pure: no three.js, no DOM.

export const WORLD_HALF = 240;
/** Beyond this radius from the crash site lie the Shard Wastes. */
export const WASTES_RADIUS = 120;
/** Crash site is flattened so the player starts on level ground. */
const CRASH_FLAT_RADIUS = 12;

export type Zone = 'plains' | 'wastes';

export function zoneAt(x: number, z: number): Zone {
  return Math.hypot(x, z) < WASTES_RADIUS ? 'plains' : 'wastes';
}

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
function fbm(x: number, z: number, seed: number): number {
  let sum = 0;
  let amp = 1;
  let freq = 1;
  let norm = 0;
  for (let o = 0; o < 4; o++) {
    sum += (valueNoise(x * freq, z * freq, seed + o * 101) * 2 - 1) * amp;
    norm += amp;
    amp *= 0.5;
    freq *= 2.1;
  }
  return sum / norm;
}

function smoothstep(e0: number, e1: number, v: number): number {
  const t = Math.min(1, Math.max(0, (v - e0) / (e1 - e0)));
  return t * t * (3 - 2 * t);
}

export function terrainHeight(seed: number, x: number, z: number): number {
  const r = Math.hypot(x, z);
  const amplitude = 7 + 15 * smoothstep(WASTES_RADIUS - 30, WASTES_RADIUS + 30, r);
  const raw = fbm(x / 55, z / 55, seed) * amplitude + fbm(x / 9, z / 9, seed + 7) * 0.6;
  const flatten = smoothstep(CRASH_FLAT_RADIUS, CRASH_FLAT_RADIUS * 2.5, r);
  return raw * flatten;
}

/** Hive location: deterministic per seed, deep in the wastes. */
export function hivePosition(seed: number): { x: number; z: number } {
  const angle = hash2(17, 31, seed) * Math.PI * 2;
  const dist = WASTES_RADIUS + 75;
  return { x: Math.cos(angle) * dist, z: Math.sin(angle) * dist };
}
