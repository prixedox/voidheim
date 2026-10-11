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
  blizzard: { fog: 0.75, color: 0xffffff, fall: 6, size: 0.09, drift: 9 },
  shard_storm: { fog: 0.55, color: P.crystal, fall: 2, size: 0.06, drift: 12 },
};

const COUNT = 1800;
const BOX = 50;

export class Weather {
  kind: WeatherKind = 'clear';
  private biome: Biome | null = null;
  private timer = 0;
  private fog = 0;
  private readonly points: THREE.Points;
  private readonly offsets = new Float32Array(COUNT * 3);

  constructor(scene: THREE.Scene) {
    for (let i = 0; i < COUNT * 3; i++) this.offsets[i] = Math.random() * BOX;
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(COUNT * 3), 3));
    this.points = new THREE.Points(geo, new THREE.PointsMaterial({ size: 0.06, transparent: true, opacity: 0.7, depthWrite: false }));
    this.points.frustumCulled = false;
    this.points.visible = false;
    scene.add(this.points);
  }

  /** Advance weather; returns the fog pull-in (0..1) the world should use. */
  update(dt: number, biome: Biome, focus: THREE.Vector3, time: number): number {
    this.timer -= dt;
    if (biome !== this.biome || this.timer <= 0) {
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
