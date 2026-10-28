// Our own surfaces, generated in code rather than loaded from photo textures: tileable noise primitives, a
// recipe per surface that gives colour, height, ambient occlusion, roughness and metalness at each point, and a
// builder that turns a recipe into albedo, normal and "arm" (AO, roughness, metalness) pixel arrays.
import { mulberry32 } from '../sim/rng';

// ---------- tileable noise ----------

/** Value noise on a `cells`-wide lattice that wraps, so textures tile. Returns 0..1. */
export function noise(cells: number, seed: number): (u: number, v: number) => number {
  const rand = mulberry32(seed);
  const lattice = Float32Array.from({ length: cells * cells }, () => rand());
  return (u, v) => {
    const x = u * cells;
    const y = v * cells;
    const i = Math.floor(x);
    const j = Math.floor(y);
    const fx = x - i;
    const fy = y - j;
    const sx = fx * fx * (3 - 2 * fx);
    const sy = fy * fy * (3 - 2 * fy);
    const i0 = ((i % cells) + cells) % cells;
    const j0 = ((j % cells) + cells) % cells;
    const i1 = (i0 + 1) % cells;
    const j1 = (j0 + 1) % cells;
    const a = lattice[j0 * cells + i0] + (lattice[j0 * cells + i1] - lattice[j0 * cells + i0]) * sx;
    const b = lattice[j1 * cells + i0] + (lattice[j1 * cells + i1] - lattice[j1 * cells + i0]) * sx;
    return a + (b - a) * sy;
  };
}

/** Fractal noise from `octaves` layers starting at `base` cells, roughly 0..1. */
export function fbm(seed: number, base: number, octaves: number): (u: number, v: number) => number {
  const layers = Array.from({ length: octaves }, (_, o) => noise(base << o, seed + o * 31));
  return (u, v) => {
    let sum = 0;
    let amp = 1;
    let norm = 0;
    for (const layer of layers) {
      sum += layer(u, v) * amp;
      norm += amp;
      amp *= 0.5;
    }
    return sum / norm;
  };
}

export interface Cell {
  /** Distance to the nearest point, in cell units. */
  f1: number;
  /** Distance to the second-nearest. */
  f2: number;
  /** The nearest point's id, 0..1. */
  id: number;
}

/** Tileable cell (Worley) noise over `cells`² jittered points. */
export function cellular(cells: number, seed: number, jitter = 1): (u: number, v: number) => Cell {
  const rand = mulberry32(seed);
  const pts = Float32Array.from({ length: cells * cells * 2 }, () => 0.5 + (rand() - 0.5) * jitter);
  return (u, v) => {
    const x = u * cells;
    const y = v * cells;
    const ci = Math.floor(x);
    const cj = Math.floor(y);
    let f1 = 9;
    let f2 = 9;
    let id = 0;
    for (let dj = -1; dj <= 1; dj++) {
      for (let di = -1; di <= 1; di++) {
        const i = ci + di;
        const j = cj + dj;
        const k = (((j % cells) + cells) % cells) * cells + (((i % cells) + cells) % cells);
        const d = Math.hypot(i + pts[k * 2] - x, j + pts[k * 2 + 1] - y);
        if (d < f1) {
          f2 = f1;
          f1 = d;
          id = k;
        } else if (d < f2) {
          f2 = d;
        }
      }
    }
    return { f1, f2, id: id / (cells * cells) };
  };
}

export const clamp01 = (v: number) => Math.min(1, Math.max(0, v));
export const smooth = (a: number, b: number, v: number) => {
  const t = clamp01((v - a) / (b - a));
  return t * t * (3 - 2 * t);
};
const mix = (a: number, b: number, t: number) => a + (b - a) * t;

// ---------- recipes ----------

/** A surface at one point: colour (sRGB 0..1), height (0..1), ambient occlusion, roughness, metalness (0..1). */
export interface Texel {
  r: number;
  g: number;
  b: number;
  h: number;
  ao: number;
  rough: number;
  metal: number;
}

export type Recipe = (u: number, v: number) => Texel;

type Rgb = [number, number, number];
const rgb = (hex: number): Rgb => [((hex >> 16) & 255) / 255, ((hex >> 8) & 255) / 255, (hex & 255) / 255];
const blend = (a: Rgb, b: Rgb, t: number): Rgb => [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];
const shade = (c: Rgb, k: number): Rgb => [c[0] * k, c[1] * k, c[2] * k];
const texel = (c: Rgb, h: number, rough: number, ao = 1, metal = 0): Texel => ({ r: c[0], g: c[1], b: c[2], h, ao, rough, metal });

/** Plains turf: teal-green alien moss over dark soil, with pale pebbles and fine blade speckle. */
function plainsTurf(): Recipe {
  const patches = fbm(101, 4, 4);
  const speckle = noise(128, 102);
  const pebbles = cellular(40, 103, 0.9);
  const moss: Rgb = rgb(0x3d5e3a);
  const soil: Rgb = rgb(0x4e3e2c);
  return (u, v) => {
    const p = patches(u, v);
    const cover = smooth(0.38, 0.62, p);
    const fleck = speckle(u, v);
    let c = blend(soil, shade(moss, 0.85 + fleck * 0.35), cover);
    const pb = pebbles(u, v);
    const stone = pb.id > 0.88 ? smooth(0.3, 0.16, pb.f1) * (1 - cover * 0.8) : 0;
    c = blend(c, rgb(0x8a857a), stone);
    return texel(c, 0.4 * cover + 0.3 * fleck * cover + 0.5 * stone, 0.85 - 0.2 * stone, 1 - 0.25 * (1 - cover) * (1 - stone));
  };
}

/** Forest floor: dark violet fungal litter, fibrous strands and scattered pale spore caps. */
function fungalLitter(): Recipe {
  const base = fbm(201, 6, 4);
  const strands = fbm(202, 10, 3);
  const caps = cellular(18, 203, 0.95);
  const dark: Rgb = rgb(0x3a2a38);
  const light: Rgb = rgb(0x6a4a62);
  return (u, v) => {
    const b = base(u, v);
    const s = 1 - Math.abs(strands(u, v) * 2 - 1);
    const fibre = Math.pow(s, 8);
    let c = blend(dark, light, b);
    c = blend(c, rgb(0x8a6a7a), fibre * 0.6);
    const cp = caps(u, v);
    const cap = cp.id > 0.78 ? smooth(0.3, 0.12, cp.f1) : 0;
    c = blend(c, rgb(0xc89ab8), cap);
    return texel(c, 0.35 * b + 0.3 * fibre + 0.6 * cap, 0.8 - 0.3 * cap, 0.75 + 0.25 * b);
  };
}

/** Marsh mud: olive-brown and wet, darker and glossier where water pools. */
function marshMud(): Recipe {
  const base = fbm(301, 5, 4);
  const pools = fbm(302, 3, 3);
  const grit = noise(96, 303);
  const mud: Rgb = rgb(0x4a4430);
  const dry: Rgb = rgb(0x6a5e3e);
  return (u, v) => {
    const wet = smooth(0.5, 0.65, pools(u, v));
    const b = base(u, v);
    let c = blend(dry, mud, 0.5 + 0.5 * b);
    c = shade(c, 1 - 0.35 * wet);
    c = blend(c, rgb(0x2e3420), wet * 0.4);
    return texel(c, (1 - wet) * (0.4 + 0.3 * b + 0.1 * grit(u, v)), mix(0.8, 0.18, wet), 0.85 + 0.15 * b);
  };
}

/** Snow: wind ripples with blue shadow in their troughs and the odd glint of ice. */
function snow(): Recipe {
  const warp = fbm(401, 3, 3);
  const drift = fbm(402, 6, 4);
  const glints = noise(160, 403);
  const white: Rgb = rgb(0xe6edf5);
  const blueShadow: Rgb = rgb(0xa9bdd6);
  return (u, v) => {
    const ripple = 0.5 + 0.5 * Math.sin((v * 14 + warp(u, v) * 3) * Math.PI * 2);
    const d = drift(u, v);
    let c = blend(blueShadow, white, 0.55 + 0.45 * ripple * d);
    const glint = glints(u, v) > 0.93 ? 1 : 0;
    c = blend(c, [1, 1, 1], glint * 0.5);
    return texel(c, 0.6 * ripple + 0.4 * d, 0.75 - 0.4 * glint, 0.92 + 0.08 * ripple);
  };
}

/** Wastes: cracked, sun-baked clay in warm ochre, with crumbs of grit. */
function crackedClay(): Recipe {
  const plates = cellular(16, 501);
  const tone = fbm(502, 4, 3);
  const grit = noise(128, 503);
  const warpU = fbm(504, 6, 2);
  const warpV = fbm(505, 6, 2);
  const width = fbm(506, 8, 2);
  const clay: Rgb = rgb(0xb3875a);
  const pale: Rgb = rgb(0xc9a175);
  return (u, v) => {
    // Warped cells and a varying crack width keep the plates from reading as tiles.
    const p = plates(u + (warpU(u, v) - 0.5) * 0.06, v + (warpV(u, v) - 0.5) * 0.06);
    const w = 0.015 + 0.04 * width(u, v);
    const crack = smooth(w, 0.0, p.f2 - p.f1) * smooth(0.3, 0.55, width(v, u));
    const edge = smooth(0.2, 0.05, p.f2 - p.f1);
    let c = blend(clay, pale, tone(u, v) * 0.8 + p.id * 0.2);
    c = shade(c, 0.9 + 0.15 * grit(u, v));
    c = blend(c, rgb(0x6a4630), crack * 0.85);
    return texel(c, (1 - crack) * (0.7 - 0.2 * edge) + 0.1 * grit(u, v), 0.9, 1 - 0.6 * crack);
  };
}

/** Cliff rock: violet-grey strata, warped and fractured. */
function strataRock(): Recipe {
  const warp = fbm(601, 3, 3);
  const grain = fbm(602, 12, 3);
  const fractureCells = cellular(6, 603);
  const fwarp = fbm(604, 5, 2);
  const fractures = (u: number, v: number) => fractureCells(u + (fwarp(u, v) - 0.5) * 0.12, v + (fwarp(v, u) - 0.5) * 0.12);
  const dark: Rgb = rgb(0x5e5660);
  const light: Rgb = rgb(0x8e8690);
  return (u, v) => {
    const band = 0.5 + 0.5 * Math.sin((v * 9 + warp(u, v) * 2.5) * Math.PI * 2);
    const g = grain(u, v);
    const f = fractures(u, v);
    const crack = smooth(0.05, 0.0, f.f2 - f.f1) * smooth(0.45, 0.7, g);
    let c = blend(dark, light, 0.35 + 0.4 * band + 0.25 * g);
    c = shade(c, 1 - 0.3 * crack);
    return texel(c, 0.5 * band + 0.4 * g - 0.4 * crack, 0.8, 1 - 0.5 * crack);
  };
}

/** Paving: interlocking pressed-regolith slabs with dark seams. */
function paving(): Recipe {
  const slabs = cellular(5, 701, 0.7);
  const tone = fbm(702, 6, 3);
  const base: Rgb = rgb(0x8a8890);
  return (u, v) => {
    const s = slabs(u, v);
    const seam = smooth(0.06, 0.02, s.f2 - s.f1);
    let c = shade(base, 0.85 + 0.2 * s.id + 0.1 * tone(u, v));
    c = blend(c, rgb(0x2e2c32), seam);
    return texel(c, (1 - seam) * (0.8 + 0.1 * tone(u, v)), 0.7, 1 - 0.6 * seam);
  };
}

/** Terrain layers in the order the terrain shader expects (see world.ts). */
export const TERRAIN_RECIPES: (() => Recipe)[] = [plainsTurf, fungalLitter, marshMud, snow, crackedClay, strataRock, paving];

// ---------- building ----------

export interface SurfacePixels {
  albedo: Uint8Array<ArrayBuffer>;
  normal: Uint8Array<ArrayBuffer>;
  /** R ambient occlusion, G roughness, B metalness. */
  arm: Uint8Array<ArrayBuffer>;
}

/**
 * Render a recipe at `size`² into RGBA pixel arrays. Rows run bottom-up, matching three's flipY convention for
 * data textures, so normal maps keep their green direction.
 */
export function buildSurface(recipe: Recipe, size: number, bumpiness = 4): SurfacePixels {
  const n = size * size;
  const heights = new Float32Array(n);
  const albedo = new Uint8Array(n * 4);
  const arm = new Uint8Array(n * 4);
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const t = recipe(x / size, y / size);
      const i = y * size + x;
      heights[i] = t.h;
      albedo[i * 4] = Math.round(255 * clamp01(t.r));
      albedo[i * 4 + 1] = Math.round(255 * clamp01(t.g));
      albedo[i * 4 + 2] = Math.round(255 * clamp01(t.b));
      albedo[i * 4 + 3] = 255;
      arm[i * 4] = Math.round(255 * clamp01(t.ao));
      arm[i * 4 + 1] = Math.round(255 * clamp01(t.rough));
      arm[i * 4 + 2] = Math.round(255 * clamp01(t.metal));
      arm[i * 4 + 3] = 255;
    }
  }
  const normal = new Uint8Array(n * 4);
  const h = (x: number, y: number) => heights[((y + size) % size) * size + ((x + size) % size)];
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const dx = (h(x + 1, y) - h(x - 1, y)) * bumpiness;
      const dy = (h(x, y + 1) - h(x, y - 1)) * bumpiness;
      const len = Math.hypot(dx, dy, 1);
      const i = (y * size + x) * 4;
      normal[i] = Math.round((-dx / len * 0.5 + 0.5) * 255);
      normal[i + 1] = Math.round((-dy / len * 0.5 + 0.5) * 255);
      normal[i + 2] = Math.round((1 / len * 0.5 + 0.5) * 255);
      normal[i + 3] = 255;
    }
  }
  return { albedo, normal, arm };
}
