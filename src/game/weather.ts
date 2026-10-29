// Per-biome weather: fog pull-in, particles, and the hazards some of it brings (acid rain wets, blizzards freeze).
import * as THREE from 'three';
import { P } from './palette';
import type { Biome } from '../sim/terrain';

export type WeatherKind = 'clear' | 'dust' | 'spores' | 'acid_rain' | 'blizzard' | 'shard_storm';

export const WEATHER_NAMES: Record<WeatherKind, string> = {
  clear: 'Clear', dust: 'Dust', spores: 'Spore haze', acid_rain: 'Acid rain', blizzard: 'Blizzard', shard_storm: 'Shard storm',
};

const TABLE: Record<Biome, [WeatherKind, number][]> = {
  plains: [['clear', 70], ['dust', 30]],
  forest: [['clear', 50], ['spores', 50]],
  marsh: [['clear', 40], ['acid_rain', 60]],
  frost: [['clear', 50], ['blizzard', 50]],
  wastes: [['clear', 50], ['dust', 20], ['shard_storm', 30]],
  edge: [['shard_storm', 100]],
};

const LOOK: Record<WeatherKind, { fog: number; color: number; fall: number; size: number; drift: number }> = {
  clear: { fog: 0, color: 0xffffff, fall: 0, size: 0, drift: 0 },
  dust: { fog: 0.45, color: P.ochre, fall: 0.5, size: 0.06, drift: 6 },
  spores: { fog: 0.35, color: P.acid, fall: -0.4, size: 0.07, drift: 1 },
  acid_rain: { fog: 0.4, color: P.acid, fall: 22, size: 0.04, drift: 1 },
  blizzard: { fog: 0.75, color: 0xffffff, fall: 6, size: 0.22, drift: 9 },
  shard_storm: { fog: 0.55, color: P.crystal, fall: 2, size: 0.06, drift: 12 },
};

const COUNT = 1800;
const BOX = 30;

/**
 * Motes that are always in the air, weather or not: pollen on the plains, spores in the forest, fireflies over
 * the marsh, ice glitter in the frost, ash in the wastes. `glow` motes light up after dark.
 */
const MOTES: Record<Biome, { color: number; size: number; rise: number; drift: number; glow: number }> = {
  plains: { color: 0xffe6a0, size: 0.05, rise: 0.15, drift: 0.6, glow: 0 },
  forest: { color: 0xc58cff, size: 0.09, rise: 0.25, drift: 0.3, glow: 1 },
  marsh: { color: 0xb8ff6a, size: 0.08, rise: 0.05, drift: 0.4, glow: 1 },
  frost: { color: 0xe8f6ff, size: 0.04, rise: -0.2, drift: 0.8, glow: 0 },
  wastes: { color: 0xc9a27a, size: 0.05, rise: -0.1, drift: 1.2, glow: 0 },
  edge: { color: 0xff7ad9, size: 0.07, rise: 0.4, drift: 2, glow: 1 },
};
const MOTE_COUNT = 450;
const MOTE_BOX = 36;

export class Weather {
  kind: WeatherKind = 'clear';
  private biome: Biome | null = null;
  private timer = 0;
  private fog = 0;
  /** Co-op guests take the host's weather instead of rolling their own. */
  private following = false;
  private readonly points: THREE.Points;
  private readonly offsets = new Float32Array(COUNT * 3);
  private readonly motes: THREE.Points;
  /** How many of the MOTE_COUNT motes fly (a quality setting). */
  private moteCount = MOTE_COUNT;
  private readonly moteOffsets = new Float32Array(MOTE_COUNT * 4);

  constructor(scene: THREE.Scene) {
    for (let i = 0; i < COUNT * 3; i++) this.offsets[i] = Math.random() * BOX;
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(COUNT * 3), 3));
    // Round flakes and drops; they write depth past a small alpha cut, so the air pass fogs each at its own
    // distance instead of washing them out as if they were sky.
    this.points = new THREE.Points(geo, new THREE.PointsMaterial({ size: 0.06, map: softDot(), transparent: true, opacity: 0.85, alphaTest: 0.25, depthWrite: true }));
    this.points.frustumCulled = false;
    this.points.visible = false;
    scene.add(this.points);
    for (let i = 0; i < MOTE_COUNT * 4; i++) this.moteOffsets[i] = Math.random() * MOTE_BOX;
    const moteGeo = new THREE.BufferGeometry();
    moteGeo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(MOTE_COUNT * 3), 3));
    this.motes = new THREE.Points(moteGeo, new THREE.PointsMaterial({
      size: 0.06, map: softDot(), transparent: true, opacity: 0.8, depthWrite: false, blending: THREE.AdditiveBlending,
    }));
    this.motes.frustumCulled = false;
    scene.add(this.motes);
  }

  /** Fly `share` (0 … 1) of the motes. */
  setMoteShare(share: number): void {
    this.moteCount = Math.round(MOTE_COUNT * share);
    this.motes.geometry.setDrawRange(0, this.moteCount);
  }

  /** Drift the always-on motes around `focus`; `daylight` 0 … 1 decides how much the glowing ones shine. */
  updateMotes(biome: Biome, focus: THREE.Vector3, time: number, daylight: number, visible: boolean): void {
    this.motes.visible = visible;
    if (!visible) return;
    const look = MOTES[biome];
    const mat = this.motes.material as THREE.PointsMaterial;
    // Glowing motes shine at night and nearly vanish by day; plain ones are faint flecks, a little brighter by day.
    const shine = look.glow ? 0.15 + 1.6 * (1 - daylight) : 0.35 + 0.35 * daylight;
    mat.color.setHex(look.color).multiplyScalar(shine);
    mat.size = look.size;
    const pos = this.motes.geometry.attributes.position as THREE.BufferAttribute;
    for (let i = 0; i < this.moteCount; i++) {
      const o = i * 4;
      const phase = this.moteOffsets[o + 3];
      // Each mote wanders on its own slow loop as well as riding the drift.
      const x = wrapIn(this.moteOffsets[o] + time * look.drift + Math.sin(time * 0.5 + phase) * 0.8 - focus.x, MOTE_BOX) + focus.x - MOTE_BOX / 2;
      const y = wrapIn(this.moteOffsets[o + 1] + time * look.rise + Math.sin(time * 0.7 + phase * 2) * 0.4 - focus.y, MOTE_BOX / 3) + focus.y - 2;
      const z = wrapIn(this.moteOffsets[o + 2] + time * look.drift * 0.3 + Math.cos(time * 0.4 + phase) * 0.8 - focus.z, MOTE_BOX) + focus.z - MOTE_BOX / 2;
      pos.setXYZ(i, x, y, z);
    }
    pos.needsUpdate = true;
  }

  /** Co-op guests: show `kind`, the host's weather, from now on. */
  follow(kind: WeatherKind): void {
    this.following = true;
    this.kind = kind;
  }

  /** Advance weather; returns the fog pull-in (0..1) the world should use. */
  update(dt: number, biome: Biome, focus: THREE.Vector3, time: number): number {
    this.timer -= dt;
    if (!this.following && (biome !== this.biome || this.timer <= 0)) {
      this.biome = biome;
      this.timer = 120 + Math.random() * 120;
      this.kind = roll(TABLE[biome], Math.random());
    }
    const look = LOOK[this.kind];
    this.fog += (look.fog - this.fog) * Math.min(1, dt * 0.3);
    this.points.visible = look.size > 0;
    if (this.points.visible) {
      const mat = this.points.material as THREE.PointsMaterial;
      mat.color.setHex(look.color);
      mat.size = look.size;
      const pos = this.points.geometry.attributes.position as THREE.BufferAttribute;
      // Particles live in a box that wraps around the camera, so motion is just modular arithmetic.
      for (let i = 0; i < COUNT; i++) {
        const ox = this.offsets[i * 3];
        const oy = this.offsets[i * 3 + 1];
        const oz = this.offsets[i * 3 + 2];
        const x = wrap(ox + time * look.drift - focus.x) + focus.x - BOX / 2;
        const y = wrap(oy - time * look.fall - focus.y) + focus.y - BOX / 4;
        const z = wrap(oz + time * look.drift * 0.4 - focus.z) + focus.z - BOX / 2;
        pos.setXYZ(i, x, y, z);
      }
      pos.needsUpdate = true;
    }
    return this.fog;
  }

  get wetting(): boolean {
    return this.kind === 'acid_rain';
  }

  get freezing(): boolean {
    return this.kind === 'blizzard';
  }
}

function wrap(v: number): number {
  return ((v % BOX) + BOX) % BOX;
}

function roll(table: [WeatherKind, number][], r: number): WeatherKind {
  const total = table.reduce((s, [, w]) => s + w, 0);
  let acc = 0;
  for (const [k, w] of table) {
    acc += w / total;
    if (r < acc) return k;
  }
  return table[table.length - 1][0];
}

function wrapIn(v: number, size: number): number {
  return ((v % size) + size) % size;
}

/** A soft round dot for motes, so they read as specks of light rather than squares. */
function softDot(): THREE.Texture {
  const c = document.createElement('canvas');
  c.width = c.height = 32;
  const ctx = c.getContext('2d');
  if (!ctx) throw new Error('2D canvas context unavailable; cannot draw the mote texture');
  const g = ctx.createRadialGradient(16, 16, 0, 16, 16, 16);
  g.addColorStop(0, 'rgba(255,255,255,1)');
  g.addColorStop(0.4, 'rgba(255,255,255,0.5)');
  g.addColorStop(1, 'rgba(255,255,255,0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 32, 32);
  return new THREE.CanvasTexture(c);
}
