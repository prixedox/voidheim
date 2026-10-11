// Printed-look surface patterns, as pure functions of tile coordinates u, v in [0, 1).
// Every pattern tiles seamlessly. `ink` darkens the albedo (0 = paper white), `h` is the bump height.

export interface Sample {
  h: number;
  ink: number;
}

export type Pattern = (u: number, v: number) => Sample;

const fract = (x: number) => x - Math.floor(x);
const mod = (a: number, n: number) => ((a % n) + n) % n;
const smooth = (t: number) => t * t * (3 - 2 * t);

function hash(x: number, y: number, seed: number): number {
  let h = Math.imul(x * 374761393 + y * 668265263 + seed * 1442695041, 1274126177);
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}

/** Value noise with an integer period, so it wraps at u = 1. */
function noise(u: number, v: number, period: number, seed: number): number {
  const x = u * period;
  const y = v * period;
  const ix = Math.floor(x);
  const iy = Math.floor(y);
  const fx = smooth(x - ix);
  const fy = smooth(y - iy);
  const at = (dx: number, dy: number) => hash(mod(ix + dx, period), mod(iy + dy, period), seed);
  const a = at(0, 0) + (at(1, 0) - at(0, 0)) * fx;
  const b = at(0, 1) + (at(1, 1) - at(0, 1)) * fx;
  return a + (b - a) * fy;
}

function fbm(u: number, v: number, period: number, seed: number, octaves = 4): number {
  let sum = 0;
  let amp = 0.5;
  let norm = 0;
  for (let o = 0; o < octaves; o++) {
    sum += noise(u, v, period << o, seed + o * 17) * amp;
    norm += amp;
    amp *= 0.5;
  }
  return sum / norm;
}

/** Distance to the nearest and second-nearest jittered cell point, wrapping at the tile edge. */
function voronoi(u: number, v: number, cells: number, seed: number): { d1: number; d2: number; id: number } {
  const x = u * cells;
  const y = v * cells;
  const ix = Math.floor(x);
  const iy = Math.floor(y);
  let d1 = 9;
  let d2 = 9;
  let id = 0;
  for (let dy = -1; dy <= 1; dy++) {
    for (let dx = -1; dx <= 1; dx++) {
      const cx = mod(ix + dx, cells);
      const cy = mod(iy + dy, cells);
      const px = ix + dx + 0.15 + 0.7 * hash(cx, cy, seed);
      const py = iy + dy + 0.15 + 0.7 * hash(cx, cy, seed + 1);
      const d = Math.hypot(px - x, py - y);
      if (d < d1) {
        d2 = d1;
        d1 = d;
        id = hash(cx, cy, seed + 2);
      } else if (d < d2) d2 = d;
    }
  }
  return { d1, d2, id };
}

/** Round halftone dot on an n×n grid; returns 1 inside the dot. `size` is the radius in cells (0..0.7). */
function dot(u: number, v: number, n: number, size: number): number {
  const dx = fract(u * n) - 0.5;
  const dy = fract(v * n) - 0.5;
  return Math.hypot(dx, dy) < size ? 1 : 0;
}

/** Soft line mask: 1 on the line (or past it), fading to 0 at `width`. */
const line = (dist: number, width: number) => Math.max(0, 1 - Math.max(0, dist) / width);

// ---------- terrain ----------

/** Plains: topographic contour lines over a gently posterised fbm. */
export const contours: Pattern = (u, v) => {
  const f = fbm(u, v, 4, 11);
  const bands = f * 14;
  const edge = Math.min(fract(bands), 1 - fract(bands));
  const tone = Math.floor(f * 4) / 4;
  return { h: f, ink: 0.18 * tone + 0.5 * line(edge, 0.09) };
};

/** Spore forest: halftone spore dots sized by noise, threaded with mycelium veins. */
export const spores: Pattern = (u, v) => {
  const f = fbm(u, v, 4, 23);
  const veinNoise = fbm(u, v, 3, 29, 3);
  const vein = line(Math.abs(veinNoise - 0.5), 0.025);
  const d = dot(u + 0.5 / 28, v, 28, 0.08 + 0.32 * f);
  return { h: f * 0.6 + vein * 0.4, ink: 0.45 * d + 0.55 * vein };
};

/** Acid marsh: concentric ripple rings from a few wrapped centres. */
export const ripples: Pattern = (u, v) => {
  const { d1 } = voronoi(u, v, 3, 31);
  const ring = Math.abs(Math.sin(d1 * 22));
  const f = fbm(u, v, 4, 37, 3);
  return { h: ring * 0.5 + f * 0.5, ink: 0.4 * (ring > 0.75 ? 1 : 0) + 0.2 * Math.floor(f * 3) / 3 };
};

/** Frost: flat-shaded ice facets with dark seams. */
export const facets: Pattern = (u, v) => {
  const { d1, d2, id } = voronoi(u, v, 7, 41);
  const seam = line(d2 - d1, 0.06);
  return { h: id * 0.7 + (1 - seam) * 0.3, ink: 0.12 * Math.floor(id * 3) + 0.5 * seam };
};

/** Shard wastes: sun-baked crust broken into irregular plates, with sand speckle. */
export const crackedCrust: Pattern = (u, v) => {
  const wobble = (fbm(u, v, 8, 53, 2) - 0.5) * 0.08;
  const { d1, d2, id } = voronoi(u + wobble, v - wobble, 11, 59);
  const crack = line(d2 - d1, 0.07);
  const speckle = dot(u, v, 40, 0.12) * (fbm(u, v, 5, 47, 2) > 0.55 ? 1 : 0);
  return { h: (1 - crack) * (0.7 + 0.3 * id), ink: 0.1 * Math.floor(id * 3) + 0.55 * crack + 0.25 * speckle };
};

// ---------- props ----------

/** Rock: diagonal pen hatching, denser in the noise's shadows. */
export const hatch: Pattern = (u, v) => {
  const f = fbm(u, v, 3, 61);
  const stroke = fract((u + v) * 24);
  const density = 0.15 + 0.5 * (1 - f);
  return { h: f, ink: 0.5 * (stroke < density ? 1 : 0) * (f < 0.6 ? 1 : 0.4) };
};

/** Hull and wall panels: plate seams with rivets in the corners. */
export const plates: Pattern = (u, v) => {
  const px = fract(u * 2);
  const py = fract(v * 2);
  const seam = line(Math.min(px, 1 - px, py, 1 - py), 0.025);
  const rivet = [0.07, 0.93].some((a) => [0.07, 0.93].some((b) => Math.hypot(px - a, py - b) < 0.025)) ? 1 : 0;
  const grime = fbm(u, v, 4, 67, 3);
  return { h: 1 - seam * 0.8 + rivet * 0.5, ink: 0.6 * seam + 0.35 * rivet + 0.12 * Math.floor(grime * 3) / 3 };
};

/** Floor plate: raised diamond tread. */
export const tread: Pattern = (u, v) => {
  const n = 10;
  const a = Math.abs(fract(u * n + v * n) - 0.5);
  const b = Math.abs(fract(u * n - v * n) - 0.5);
  const diamond = a < 0.12 && b > 0.2 && b < 0.45 ? 1 : 0;
  return { h: 0.4 + diamond * 0.6, ink: 0.25 * diamond + 0.1 * fbm(u, v, 4, 71, 2) };
};

/** Suit fabric: quilted diamonds with stitch dots. */
export const quilt: Pattern = (u, v) => {
  const n = 6;
  const a = Math.abs(fract(u * n + v * n) - 0.5);
  const b = Math.abs(fract(u * n - v * n) - 0.5);
  const stitch = Math.min(a, b);
  const dots = dot(u, v, n * 8, 0.18) * line(stitch, 0.05);
  return { h: Math.min(0.5 - a, 0.5 - b) * 2, ink: 0.3 * line(stitch, 0.03) + 0.4 * dots };
};

/** Fungal stalks and timber: growth rings across, fibres along. */
export const rings: Pattern = (u, v) => {
  const f = fbm(u, v, 4, 79, 3);
  const ring = line(Math.abs(fract(v * 6 + f * 0.4) - 0.5), 0.08);
  const fibre = fract(u * 16 + f) < 0.12 ? 1 : 0;
  return { h: 1 - ring * 0.7, ink: 0.55 * ring + 0.2 * fibre };
};

/** Creature hide: overlapping scales. */
export const scales: Pattern = (u, v) => {
  const n = 8;
  const y = v * n;
  const row = Math.floor(y);
  const x = u * n + (row % 2) * 0.5;
  const dx = fract(x) - 0.5;
  const dy = fract(y);
  const r = Math.hypot(dx, dy);
  const rim = line(Math.abs(r - 0.48), 0.06);
  return { h: Math.max(0, 0.5 - r) * 2, ink: 0.5 * rim + 0.15 * (r < 0.25 ? 1 : 0) };
};

/** Rust and salvage: blotchy halftone corrosion. */
export const corrosion: Pattern = (u, v) => {
  const f = fbm(u, v, 4, 83);
  const d = dot(u, v, 22, f > 0.5 ? (f - 0.5) * 1.3 : 0);
  return { h: f, ink: 0.2 * Math.floor(f * 3) / 3 + 0.45 * d };
};
