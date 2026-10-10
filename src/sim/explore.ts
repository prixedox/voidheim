// Fog-of-war grid for the map. One byte per cell (0 hidden, 1 seen). Pure.
import { WORLD_HALF } from './terrain';

export const EXPLORE_CELL = 8;
export const EXPLORE_SIZE = (WORLD_HALF * 2) / EXPLORE_CELL;

export function newExplored(): Uint8Array {
  return new Uint8Array(EXPLORE_SIZE * EXPLORE_SIZE);
}

/** Reveal every cell whose centre lies within `radius` of (x, z). Returns true if anything changed. */
export function markExplored(grid: Uint8Array, x: number, z: number, radius: number): boolean {
  let changed = false;
  const r = Math.ceil(radius / EXPLORE_CELL);
  const ci = Math.floor((x + WORLD_HALF) / EXPLORE_CELL);
  const cj = Math.floor((z + WORLD_HALF) / EXPLORE_CELL);
  for (let j = cj - r; j <= cj + r; j++) {
    for (let i = ci - r; i <= ci + r; i++) {
      if (i < 0 || j < 0 || i >= EXPLORE_SIZE || j >= EXPLORE_SIZE) continue;
      const cx = (i + 0.5) * EXPLORE_CELL - WORLD_HALF;
      const cz = (j + 0.5) * EXPLORE_CELL - WORLD_HALF;
      if (Math.hypot(cx - x, cz - z) > radius) continue;
      const k = j * EXPLORE_SIZE + i;
      if (!grid[k]) {
        grid[k] = 1;
        changed = true;
      }
    }
  }
  return changed;
}

export function isExplored(grid: Uint8Array, i: number, j: number): boolean {
  return grid[j * EXPLORE_SIZE + i] === 1;
}

export function encodeExplored(grid: Uint8Array): string {
  let bin = '';
  for (const b of grid) bin += String.fromCharCode(b);
  return btoa(bin);
}

export function decodeExplored(s: string): Uint8Array {
  if (s === '') return newExplored();
  let bin: string;
  try {
    bin = atob(s);
  } catch {
    throw new Error('explored map is not valid base64');
  }
  if (bin.length !== EXPLORE_SIZE * EXPLORE_SIZE) {
    throw new Error(`explored map has ${bin.length} cells, expected ${EXPLORE_SIZE * EXPLORE_SIZE}`);
  }
  const grid = newExplored();
  for (let k = 0; k < bin.length; k++) {
    const v = bin.charCodeAt(k);
    if (v > 1) throw new Error(`explored map cell ${k} has value ${v}, expected 0 or 1`);
    grid[k] = v;
  }
  return grid;
}
