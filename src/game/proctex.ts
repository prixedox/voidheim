// Our own surface textures, generated at load time instead of loaded from image files: chitin plates, mottled
// hide, small scales and veined membrane, each as a light greyscale albedo (materials tint it), a normal map
// from its height field, and a mask of glowing spots. Seeded, so every run makes the same textures.
import * as THREE from 'three';
import { mulberry32 } from '../sim/rng';

export type SkinKind = 'chitin' | 'hide' | 'scales' | 'membrane';

export interface Skin {
  map: THREE.Texture;
  normalMap: THREE.Texture;
  /** White where bioluminescent spots glow, black elsewhere. */
  glowMap: THREE.Texture;
}

const SIZE = 256;
/** How many times each skin tiles across a body part's UVs (around, along). */
const REPEAT: Record<SkinKind, [number, number]> = { chitin: [3, 2], hide: [2, 2], scales: [4, 3], membrane: [2, 1] };

/** Tileable value noise on a `cells`-wide lattice. */
function noise(cells: number, seed: number): (u: number, v: number) => number {
  const rand = mulberry32(seed);
  const lattice = Array.from({ length: cells * cells }, () => rand());
  const at = (i: number, j: number) => lattice[((j + cells) % cells) * cells + ((i + cells) % cells)];
  return (u, v) => {
    const x = u * cells;
    const y = v * cells;
    const i = Math.floor(x);
    const j = Math.floor(y);
    const fx = x - i;
    const fy = y - j;
    const sx = fx * fx * (3 - 2 * fx);
    const sy = fy * fy * (3 - 2 * fy);
    const a = at(i, j) + (at(i + 1, j) - at(i, j)) * sx;
    const b = at(i, j + 1) + (at(i + 1, j + 1) - at(i, j + 1)) * sx;
    return a + (b - a) * sy;
  };
}

/** Fractal noise from several octaves of tileable value noise, roughly 0..1. */
function fbm(seed: number, base: number, octaves: number): (u: number, v: number) => number {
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

/** Tileable cell noise: distance to the nearest and second-nearest of `cells`² jittered points, and the cell's id. */
function cellular(cells: number, seed: number): (u: number, v: number) => { f1: number; f2: number; id: number } {
  const rand = mulberry32(seed);
  const pts = Array.from({ length: cells * cells }, () => [rand(), rand()]);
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
        const k = ((j % cells) + cells) % cells * cells + ((i % cells) + cells) % cells;
        const d = Math.hypot(i + pts[k][0] - x, j + pts[k][1] - y);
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

/** Height (0..1) and albedo brightness (0..1) of each skin at (u, v). */
function surface(kind: SkinKind): (u: number, v: number) => { h: number; albedo: number } {
  const grain = fbm(11, 8, 4);
  switch (kind) {
    case 'chitin': {
      // Overlapping plates: each cell domes up and darkens into its seams; plates differ a little in tone.
      const plates = cellular(7, 3);
      return (u, v) => {
        const c = plates(u, v);
        const seam = Math.min(1, (c.f2 - c.f1) * 3.2);
        const dome = Math.sqrt(seam);
        return { h: dome * 0.8 + grain(u, v) * 0.2, albedo: 0.55 + 0.25 * c.id + 0.2 * dome - (seam < 0.12 ? 0.35 : 0) };
      };
    }
    case 'hide': {
      // Mottled leathery skin with fine pores and a few wrinkles.
      const mottle = fbm(5, 4, 3);
      const pores = cellular(40, 9);
      return (u, v) => {
        const p = pores(u, v).f1;
        const wrinkle = Math.abs(Math.sin((u * 6 + mottle(u, v) * 2) * Math.PI * 2));
        return { h: 0.5 + 0.25 * grain(u, v) - 0.2 * (p < 0.15 ? 1 : 0) - 0.15 * (wrinkle < 0.08 ? 1 : 0), albedo: 0.45 + 0.4 * mottle(u, v) + 0.1 * grain(u, v) };
      };
    }
    case 'scales': {
      // Small rounded scales in staggered rows.
      const cells = cellular(18, 21);
      const tone = fbm(23, 4, 2);
      return (u, v) => {
        const c = cells(u, v);
        const bump = Math.max(0, 1 - c.f1 * 1.9);
        return { h: bump, albedo: 0.4 + 0.35 * bump + 0.25 * tone(u, v) };
      };
    }
    case 'membrane': {
      // Thin skin over branching veins.
      const veins = fbm(31, 6, 4);
      return (u, v) => {
        const ridge = 1 - Math.abs(veins(u, v) * 2 - 1);
        const vein = Math.pow(ridge, 6);
        return { h: 0.4 + 0.5 * vein, albedo: 0.6 + 0.2 * grain(u, v) - 0.35 * vein };
      };
    }
  }
}

function texture(data: Uint8Array<ArrayBuffer>, color: boolean): THREE.DataTexture {
  const t = new THREE.DataTexture(data, SIZE, SIZE, THREE.RGBAFormat);
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.magFilter = THREE.LinearFilter;
  t.minFilter = THREE.LinearMipmapLinearFilter;
  t.generateMipmaps = true;
  if (color) t.colorSpace = THREE.SRGBColorSpace;
  t.needsUpdate = true;
  return t;
}

const cache = new Map<SkinKind, Skin>();

/** The skin textures of a kind, generated on first use. */
export function skin(kind: SkinKind): Skin {
  const hit = cache.get(kind);
  if (hit) return hit;
  const at = surface(kind);
  const heights = new Float32Array(SIZE * SIZE);
  const albedo = new Uint8Array(SIZE * SIZE * 4);
  for (let y = 0; y < SIZE; y++) {
    for (let x = 0; x < SIZE; x++) {
      const s = at(x / SIZE, y / SIZE);
      const i = y * SIZE + x;
      heights[i] = s.h;
      const a = Math.round(255 * Math.min(1, Math.max(0, s.albedo)));
      albedo.set([a, a, a, 255], i * 4);
    }
  }
  // Normals from the height field's slopes (wrapping at the edges, so the texture still tiles).
  const normals = new Uint8Array(SIZE * SIZE * 4);
  const h = (x: number, y: number) => heights[((y + SIZE) % SIZE) * SIZE + ((x + SIZE) % SIZE)];
  const strength = 3;
  for (let y = 0; y < SIZE; y++) {
    for (let x = 0; x < SIZE; x++) {
      const dx = (h(x + 1, y) - h(x - 1, y)) * strength;
      const dy = (h(x, y + 1) - h(x, y - 1)) * strength;
      const len = Math.hypot(dx, dy, 1);
      normals.set([Math.round((-dx / len * 0.5 + 0.5) * 255), Math.round((-dy / len * 0.5 + 0.5) * 255), Math.round((1 / len * 0.5 + 0.5) * 255), 255], (y * SIZE + x) * 4);
    }
  }
  // Glowing spots: a sparse scatter of soft dots.
  const spots = cellular(6, 77);
  const glow = new Uint8Array(SIZE * SIZE * 4);
  for (let y = 0; y < SIZE; y++) {
    for (let x = 0; x < SIZE; x++) {
      const c = spots(x / SIZE, y / SIZE);
      // Only some cells carry a spot.
      const g = c.id > 0.55 ? Math.max(0, 1 - c.f1 * 6) : 0;
      const v = Math.round(255 * g);
      glow.set([v, v, v, 255], (y * SIZE + x) * 4);
    }
  }
  const made = { map: texture(albedo, true), normalMap: texture(normals, false), glowMap: texture(glow, true) };
  // Plates and scales tile several times around a body, so they read as many small plates, not a few huge ones.
  const repeat = REPEAT[kind];
  for (const t of [made.map, made.normalMap, made.glowMap]) t.repeat.set(repeat[0], repeat[1]);
  cache.set(kind, made);
  return made;
}
