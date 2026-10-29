// Deterministic terrain + biome layout. Pure: no three.js, no DOM.
//
// Biomes are regions: seeded sites on a jittered grid, each claiming the ground nearest to it, with borders
// warped by noise. Harder biomes tend to lie further out, but in different directions and next to each
// other, so the map isn't rings. The crash site always sits in the plains. Frost Peaks are altitude-based:
// any mountain above FROST_LINE outside the plains.
import { mulberry32 } from './rng';

/** Beyond a world's radius the void storm tears at you and pushes you back. Classic worlds are 420 m. */
export const CLASSIC_RADIUS = 420;
/** Wide worlds (v7 on): 14 times the area. */
export const WIDE_RADIUS = 1600;
/** Seeds from here up make wide worlds; every seed below is a classic world, exactly as it always was. */
export const WIDE_SEEDS = 2_000_000_000;

export function worldRadius(seed: number): number {
  return seed >= WIDE_SEEDS ? WIDE_RADIUS : CLASSIC_RADIUS;
}

/** The wide world for a seed number (any whole number). */
export function wideSeed(n: number): number {
  return WIDE_SEEDS + (Math.abs(Math.floor(n)) % 1_000_000_007);
}

/**
 * Half the side of the square every grid covers (terrain edits, the map's fog, terrain tiles): wide enough for
 * wide worlds. Classic worlds' grids began 460 m out; this one begins a whole number of edit cells further
 * (1164 of 920/864 m), so old edits move onto it exactly.
 */
export const GRID_HALF = 460 + 1164 * (920 / 864);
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

// ---------- regions ----------

export type RegionBiome = 'plains' | 'forest' | 'marsh' | 'wastes';
const REGION_BIOMES: RegionBiome[] = ['plains', 'forest', 'marsh', 'wastes'];

/** Region sites sit on a jittered grid this many metres apart. */
export const REGION_CELL = 105;
/** Sites this close to the crash site are always plains. */
export const START_PLAINS = 125;
/** Width of the blend between two regions, in metres past the border. */
const REGION_BLEND = 18;


export interface RegionSite { x: number; z: number; biome: RegionBiome }

/** Region sites per side out from the centre, to a little past the world's edge (classic worlds: 460 m). */
function regionGrid(seed: number): number {
  return Math.ceil((worldRadius(seed) + 40) / REGION_CELL) + 1;
}

const siteCache = new Map<number, RegionSite[][]>();

/**
 * The seed's region sites, indexed [i + GRID][j + GRID] by grid cell. A site's biome comes from its distance
 * out plus a random push, so a forest can sit beyond a marsh; any biome the dice left out is given to the
 * site whose roll came closest to it.
 */
export function regionSites(seed: number): RegionSite[][] {
  const cached = siteCache.get(seed);
  if (cached) return cached;
  const rand = mulberry32(seed * 2654435761 + 17);
  const radius = worldRadius(seed);
  const GRID = regionGrid(seed);
  const grid: RegionSite[][] = [];
  const scored: { site: RegionSite; score: number }[] = [];
  for (let i = -GRID; i <= GRID; i++) {
    const col: RegionSite[] = [];
    for (let j = -GRID; j <= GRID; j++) {
      const x = (i + (rand() - 0.5) * 0.8) * REGION_CELL;
      const z = (j + (rand() - 0.5) * 0.8) * REGION_CELL;
      const d = Math.hypot(x, z);
      const score = (d / radius) * 3.4 + (rand() - 0.5) * 1.8;
      const biome: RegionBiome = d < START_PLAINS ? 'plains' : score < 1.3 ? 'plains' : score < 2.1 ? 'forest' : score < 2.8 ? 'marsh' : 'wastes';
      const site = { x, z, biome };
      col.push(site);
      if (d >= START_PLAINS && d < radius) scored.push({ site, score });
    }
    grid.push(col);
  }
  const centre: Record<RegionBiome, number> = { plains: 1, forest: 1.7, marsh: 2.45, wastes: 3.2 };
  for (const b of REGION_BIOMES) {
    if (scored.some((s) => s.site.biome === b)) continue;
    const spare = scored.filter((s) => scored.filter((o) => o.site.biome === s.site.biome).length > 1);
    const pick = spare.sort((p, q) => Math.abs(p.score - centre[b]) - Math.abs(q.score - centre[b]))[0];
    if (!pick) throw new Error(`No region site left for the ${b} with seed ${seed}`);
    pick.site.biome = b;
  }
  siteCache.set(seed, grid);
  return grid;
}

// Height and biome lookups ask about the same spot back to back; remember the last answer.
let lastSeed = NaN;
let lastX = NaN;
let lastZ = NaN;
let lastDistances: Record<RegionBiome, number> = { plains: 0, forest: 0, marsh: 0, wastes: 0 };

/** Distance from (x, z), warped so borders wobble, to the nearest site of each region biome. */
function regionDistances(seed: number, x: number, z: number): Record<RegionBiome, number> {
  if (seed === lastSeed && x === lastX && z === lastZ) return lastDistances;
  const wx = x + fbm(x / 90, z / 90, seed + 601, 2) * 26;
  const wz = z + fbm(x / 90, z / 90, seed + 602, 2) * 26;
  const grid = regionSites(seed);
  const half = (grid.length - 1) / 2;
  const ci = Math.round(wx / REGION_CELL) + half;
  const cj = Math.round(wz / REGION_CELL) + half;
  const out: Record<RegionBiome, number> = { plains: Infinity, forest: Infinity, marsh: Infinity, wastes: Infinity };
  // Jitter keeps every site within 0.4 cells of its grid point, so the 3×3 cells around a spot hold its nearest sites.
  for (let i = Math.max(0, ci - 1); i <= Math.min(grid.length - 1, ci + 1); i++) {
    for (let j = Math.max(0, cj - 1); j <= Math.min(grid.length - 1, cj + 1); j++) {
      const s = grid[i][j];
      const d = Math.hypot(s.x - wx, s.z - wz);
      if (d < out[s.biome]) out[s.biome] = d;
    }
  }
  lastSeed = seed;
  lastX = x;
  lastZ = z;
  lastDistances = out;
  return out;
}

/** The region a spot belongs to, before altitude turns mountains to frost. */
export function regionAt(seed: number, x: number, z: number): RegionBiome {
  const d = regionDistances(seed, x, z);
  return REGION_BIOMES.reduce((best, b) => (d[b] < d[best] ? b : best), 'plains' as RegionBiome);
}

/** How much of each region shapes the ground here: 1 inside a region, blending across its border. */
export function regionWeights(seed: number, x: number, z: number): Record<RegionBiome, number> & { intoWild: number } {
  const d = regionDistances(seed, x, z);
  const nearest = Math.min(d.plains, d.forest, d.marsh, d.wastes);
  const raw = REGION_BIOMES.map((b) => 1 - smoothstep(0, REGION_BLEND, d[b] - nearest));
  const sum = raw.reduce((a, v) => a + v, 0);
  // How far past the plains border this spot lies: mountains rise only well away from the plains.
  const intoWild = d.plains - nearest;
  return { plains: raw[0] / sum, forest: raw[1] / sum, marsh: raw[2] / sum, wastes: raw[3] / sum, intoWild };
}

/** 0..1 how mountainous this spot is. Mountains never rise in the plains. */
export function mountainMask(seed: number, x: number, z: number, intoWild = regionWeights(seed, x, z).intoWild): number {
  return smoothstep(0.12, 0.5, fbm(x / 170, z / 170, seed + 33, 3)) * smoothstep(20, 70, intoWild);
}

export function terrainHeight(seed: number, x: number, z: number): number {
  const r = Math.hypot(x, z);
  const w = regionWeights(seed, x, z);
  const { forest, marsh, wastes } = w;
  const amplitude = 7 + 5 * forest + 15 * wastes;
  let h = fbm(x / 55, z / 55, seed) * amplitude + fbm(x / 9, z / 9, seed + 7) * 0.6;
  // The marsh sinks to just around the acid line, leaving pools in the hollows.
  const bog = Math.max(fbm(x / 30, z / 30, seed + 71) * 3 - 1, ACID_LEVEL - 1.2);
  // Pools bottom out chest-deep so you wade rather than drown.
  h = h * (1 - marsh) + bog * marsh;
  const ridges = 1 - Math.abs(fbm(x / 60, z / 60, seed + 91, 3));
  h += mountainMask(seed, x, z, w.intoWild) * (20 + 45 * ridges * ridges);
  const flatten = smoothstep(CRASH_FLAT_RADIUS, CRASH_FLAT_RADIUS * 2.5, r);
  return h * flatten;
}

export function biomeAt(seed: number, x: number, z: number, height = terrainHeight(seed, x, z)): Biome {
  const r = Math.hypot(x, z);
  if (r > worldRadius(seed)) return 'edge';
  const region = regionAt(seed, x, z);
  if (region === 'plains') return 'plains';
  if (height > FROST_LINE) return 'frost';
  return region;
}

/** True where a marsh hollow is flooded with acid. */
export function inAcid(seed: number, x: number, z: number, height = terrainHeight(seed, x, z)): boolean {
  return height < ACID_LEVEL && biomeAt(seed, x, z, height) === 'marsh';
}
