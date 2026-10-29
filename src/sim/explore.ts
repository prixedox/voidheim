// Fog-of-war grid for the map. One byte per cell (0 hidden, 1 seen). Pure.
import { GRID_HALF } from './terrain';

export const EXPLORE_CELL = 8;
export const EXPLORE_SIZE = Math.ceil((GRID_HALF * 2) / EXPLORE_CELL);

export function newExplored(): Uint8Array {
  return new Uint8Array(EXPLORE_SIZE * EXPLORE_SIZE);
}

/** Reveal every cell whose centre lies within `radius` of (x, z). Returns true if anything changed. */
export function markExplored(grid: Uint8Array, x: number, z: number, radius: number): boolean {
  let changed = false;
  const r = Math.ceil(radius / EXPLORE_CELL);
  const ci = Math.floor((x + GRID_HALF) / EXPLORE_CELL);
  const cj = Math.floor((z + GRID_HALF) / EXPLORE_CELL);
  for (let j = cj - r; j <= cj + r; j++) {
    for (let i = ci - r; i <= ci + r; i++) {
      if (i < 0 || j < 0 || i >= EXPLORE_SIZE || j >= EXPLORE_SIZE) continue;
      const cx = (i + 0.5) * EXPLORE_CELL - GRID_HALF;
      const cz = (j + 0.5) * EXPLORE_CELL - GRID_HALF;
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

/** Eight cells to a byte, then base64: a wide world's map fits a save. */
export function encodeExplored(grid: Uint8Array): string {
  let bin = '';
  for (let k = 0; k < grid.length; k += 8) {
    let byte = 0;
    for (let b = 0; b < 8; b++) if (grid[k + b]) byte |= 1 << b;
    bin += String.fromCharCode(byte);
  }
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
  const bytes = Math.ceil((EXPLORE_SIZE * EXPLORE_SIZE) / 8);
  if (bin.length !== bytes) throw new Error(`explored map has ${bin.length} bytes, expected ${bytes}`);
  const grid = newExplored();
  for (let k = 0; k < grid.length; k++) grid[k] = (bin.charCodeAt(k >> 3) >> (k & 7)) & 1;
  return grid;
}

/** Cells per side of a v9 (classic) explored map: 920 m at 8 m, one byte per cell. */
const CLASSIC_SIZE = 115;

/** A v9 save's explored map (classic grid, a byte per cell) on today's grid, encoded. */
export function classicExplored(s: string): string {
  if (s === '') return '';
  let bin: string;
  try {
    bin = atob(s);
  } catch {
    throw new Error('explored map is not valid base64');
  }
  if (bin.length !== CLASSIC_SIZE * CLASSIC_SIZE) throw new Error(`classic explored map has ${bin.length} cells, expected ${CLASSIC_SIZE * CLASSIC_SIZE}`);
  const grid = newExplored();
  for (let j = 0; j < CLASSIC_SIZE; j++) {
    for (let i = 0; i < CLASSIC_SIZE; i++) {
      if (bin.charCodeAt(j * CLASSIC_SIZE + i) !== 1) continue;
      // The classic cell's centre, in world metres, lands in one of today's cells.
      const x = (i + 0.5) * EXPLORE_CELL - 460;
      const z = (j + 0.5) * EXPLORE_CELL - 460;
      grid[Math.floor((z + GRID_HALF) / EXPLORE_CELL) * EXPLORE_SIZE + Math.floor((x + GRID_HALF) / EXPLORE_CELL)] = 1;
    }
  }
  return encodeExplored(grid);
}
