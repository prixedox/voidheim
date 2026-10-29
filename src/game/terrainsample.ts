// What a terrain tile's vertices look like, from the pure terrain functions: height (acid pools flattened to
// their surface), biome colour and blend weights, acid, and a normal taken from the height field itself, so
// neighbouring tiles light alike at their shared edge. Runs in the terrain worker, and once on the main
// thread for the coarsest tile.
import { ACID_LEVEL, biomeAt, FROST_LINE, inAcid, terrainHeight, type Biome } from '../sim/terrain';

export interface TileRequest {
  seed: number;
  /** The tile's corner (smallest x and z) and grid spacing in metres, and its vertices per side. */
  x0: number;
  z0: number;
  step: number;
  n: number;
}

export interface TileSample {
  heights: Float32Array;
  colors: Float32Array;
  weights: Float32Array;
  acid: Float32Array;
  normals: Float32Array;
}

/** Index of each biome's weight in the terrain shader's vec4 (plains is what's left over). */
const BIOME_INDEX: Record<Biome, number> = { plains: 0, forest: 1, marsh: 2, frost: 3, wastes: 4, edge: 4 };

type Rgb = [number, number, number];
/** Per-biome tints over the generated textures: low ground first, high ground second. */
const TINTS: Record<Biome, [Rgb, Rgb]> = {
  plains: [[0.6, 0.86, 0.84], [0.86, 1.0, 0.98]],
  forest: [[0.68, 0.56, 0.9], [0.9, 0.78, 1.05]],
  marsh: [[0.72, 0.64, 0.46], [0.9, 0.85, 0.66]],
  frost: [[0.82, 0.88, 1.0], [1.0, 1.0, 1.0]],
  wastes: [[1.0, 0.7, 0.56], [1.08, 0.9, 0.78]],
  edge: [[0.2, 0.18, 0.28], [0.35, 0.3, 0.45]],
};

/** Colour and weights average over a small footprint, so borders blend instead of stepping. */
const SAMPLES: [number, number][] = [[0, 0], [3, 0], [-3, 0], [0, 3], [0, -3]];

const clamp01 = (v: number) => Math.min(1, Math.max(0, v));

/** Ground height as drawn: acid pools are flat at their surface. */
export function surfaceHeight(seed: number, x: number, z: number): number {
  const h = terrainHeight(seed, x, z);
  return inAcid(seed, x, z, h) ? ACID_LEVEL : h;
}

export function sampleTile(r: TileRequest): TileSample {
  const { seed, x0, z0, step, n } = r;
  const heights = new Float32Array(n * n);
  const colors = new Float32Array(n * n * 3);
  const weights = new Float32Array(n * n * 4);
  const acid = new Float32Array(n * n);
  const normals = new Float32Array(n * n * 3);
  const w = [0, 0, 0, 0, 0];
  // Normals over at least a couple of metres, so coarse tiles aren't lit by bumps they can't show.
  const e = Math.max(step, 1);
  for (let j = 0; j < n; j++) {
    for (let i = 0; i < n; i++) {
      const v = j * n + i;
      const x = x0 + i * step;
      const z = z0 + j * step;
      const h = terrainHeight(seed, x, z);
      const wet = inAcid(seed, x, z, h);
      heights[v] = wet ? ACID_LEVEL : h;
      acid[v] = wet ? 1 : 0;
      const dx = surfaceHeight(seed, x + e, z) - surfaceHeight(seed, x - e, z);
      const dz = surfaceHeight(seed, x, z + e) - surfaceHeight(seed, x, z - e);
      const len = Math.hypot(dx, 2 * e, dz);
      normals.set([-dx / len, (2 * e) / len, -dz / len], v * 3);
      w.fill(0);
      let cr = 0;
      let cg = 0;
      let cb = 0;
      for (const [sx, sz] of SAMPLES) {
        const sh = terrainHeight(seed, x + sx, z + sz);
        const biome = biomeAt(seed, x + sx, z + sz, sh);
        w[BIOME_INDEX[biome]] += 1 / SAMPLES.length;
        const [lo, hi] = TINTS[biome];
        const k = biome === 'frost' ? clamp01((sh - FROST_LINE) / 20) : clamp01((sh + 6) / 18);
        cr += (lo[0] + (hi[0] - lo[0]) * k) / SAMPLES.length;
        cg += (lo[1] + (hi[1] - lo[1]) * k) / SAMPLES.length;
        cb += (lo[2] + (hi[2] - lo[2]) * k) / SAMPLES.length;
      }
      colors.set([cr, cg, cb], v * 3);
      weights.set([w[1], w[2], w[3], w[4]], v * 4);
    }
  }
  return { heights, colors, weights, acid, normals };
}
