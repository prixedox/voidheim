// Alien ground cover around the player, per 24 m cell, seeded per cell so it never shuffles: clumps of
// ribbon blades whose tips glow after dark, and clusters of crystal shards where the ground is cold or
// barren. Blades sway in a shader wind and shrink away at the edge of the ring so cells grow in without
// popping.
import * as THREE from 'three';
import { mulberry32 } from '../sim/rng';
import type { Biome } from '../sim/terrain';
import { signals } from './palette';
import type { World } from './world';

const CELL = 24;
/** Cells this far (in cells) from the player's cell carry ground cover: a 5×5 ring. */
const RING = 2;
const RADIUS = CELL * (RING + 0.5);
const CLUMPS_PER_M2 = 1.1;
const BLADES = 12;
const SHARD_CLUSTERS_PER_M2 = 0.05;
/** Bodies the cover bends away from at once: you, other players and the nearest creatures. */
const MAX_PUSH = 8;

/**
 * Blade density, colour (linear) and height per biome, and how many crystal clusters grow there (a share of
 * SHARD_CLUSTERS_PER_M2) in what colour.
 */
const BIOME_COVER: Record<Biome, { density: number; color: THREE.Color; height: number; shards: number; shard: THREE.Color }> = {
  plains: { density: 1, color: new THREE.Color(0.03, 0.13, 0.12), height: 0.6, shards: 0.05, shard: new THREE.Color(0.35, 0.9, 0.85) },
  forest: { density: 0.45, color: new THREE.Color(0.11, 0.05, 0.17), height: 0.7, shards: 0.1, shard: new THREE.Color(0.75, 0.4, 1) },
  marsh: { density: 0.75, color: new THREE.Color(0.14, 0.09, 0.03), height: 1.1, shards: 0, shard: new THREE.Color(1, 1, 1) },
  frost: { density: 0, color: new THREE.Color(1, 1, 1), height: 0, shards: 0.8, shard: new THREE.Color(0.6, 0.85, 1) },
  wastes: { density: 0.08, color: new THREE.Color(0.22, 0.12, 0.06), height: 0.45, shards: 1, shard: new THREE.Color(0.85, 0.45, 1) },
  edge: { density: 0, color: new THREE.Color(1, 1, 1), height: 0, shards: 0.6, shard: new THREE.Color(1, 0.3, 0.8) },
};

/** Held ground grows soft, even, calm cover (green, or the palette's held colour), and no crystal shards. */
const HELD_COVER = { density: 0.9, height: 0.5 };

/** One clump: a few tapered ribbons curling outward. UV.y runs root (0) to tip (1) for the wind, gradient and glow. */
function clumpGeometry(): THREE.BufferGeometry {
  const rand = mulberry32(7);
  const pos: number[] = [];
  const uv: number[] = [];
  const idx: number[] = [];
  for (let b = 0; b < BLADES; b++) {
    const a = rand() * Math.PI * 2;
    const r = rand() * 0.25;
    const ox = Math.cos(a) * r;
    const oz = Math.sin(a) * r;
    const face = rand() * Math.PI;
    const fx = Math.cos(face) * 0.06;
    const fz = Math.sin(face) * 0.06;
    // Ribbons arc outward from the clump's centre.
    const lean = 0.25 + rand() * 0.35;
    const h = 0.6 + rand() * 0.6;
    const base = pos.length / 3;
    // One triangle per blade (two root corners and a curling tip): the ground-cover budget is triangles.
    pos.push(ox - fx, 0, oz - fz, ox + fx, 0, oz + fz, ox + Math.cos(a) * lean, h, oz + Math.sin(a) * lean);
    uv.push(0, 0, 1, 0, 0.5, 1);
    idx.push(base, base + 1, base + 2);
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  // Normals point up: blades lit like the ground they grow from, never black on their back side.
  geo.setAttribute('normal', new THREE.Float32BufferAttribute(new Array(pos.length / 3).fill([0, 1, 0]).flat(), 3));
  geo.setIndex(idx);
  return geo;
}

/** A cluster of five leaning hexagonal shards of different heights. */
function shardGeometry(): THREE.BufferGeometry {
  const rand = mulberry32(11);
  const parts: THREE.BufferGeometry[] = [];
  for (let i = 0; i < 5; i++) {
    const h = 0.25 + rand() * 0.55;
    const g = new THREE.CylinderGeometry(0, 0.05 + rand() * 0.05, h, 6, 1);
    g.translate(0, h / 2, 0);
    g.rotateZ((rand() - 0.5) * 0.9);
    g.rotateX((rand() - 0.5) * 0.9);
    g.translate((rand() - 0.5) * 0.3, 0, (rand() - 0.5) * 0.3);
    parts.push(g.toNonIndexed());
  }
  const count = parts.reduce((n, g) => n + g.attributes.position.count, 0);
  const pos = new Float32Array(count * 3);
  let o = 0;
  for (const g of parts) {
    pos.set(g.attributes.position.array as Float32Array, o);
    o += g.attributes.position.count * 3;
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  // Flat facets catch the light like cut crystal.
  geo.computeVertexNormals();
  return geo;
}

interface Cell {
  blades: THREE.InstancedMesh;
  shards: THREE.InstancedMesh;
  outer: boolean;
}

export class Grass {
  private readonly geometry = clumpGeometry();
  private readonly shardGeo = shardGeometry();
  private readonly material: THREE.MeshStandardMaterial;
  private readonly shardMat: THREE.MeshStandardMaterial;
  /** Live cells and whether each was built at outer-ring density. */
  private readonly cells = new Map<string, Cell>();
  /** Live cells whose ground changed; each is regrown in place, one per frame, so nothing blinks out. */
  private readonly stale = new Set<string>();
  /** Share of the full clump count (a quality setting). */
  private density = 1;
  private readonly uniforms = {
    time: { value: 0 }, focus: { value: new THREE.Vector3() }, radius: { value: RADIUS - 6 }, glow: { value: 0 },
    /** Bodies pushing through the cover: xz position, push radius, unused. */
    push: { value: Array.from({ length: MAX_PUSH }, () => new THREE.Vector4(0, 0, 0, 0)) },
  };

  constructor(
    private readonly world: World,
    /** Places nothing may grow: acid, paving, under buildings. */
    private readonly blocked: (x: number, z: number) => boolean,
  ) {
    // Matte: blades scatter light, they don't mirror the sky.
    this.material = new THREE.MeshStandardMaterial({ roughness: 1, metalness: 0, side: THREE.DoubleSide, envMapIntensity: 0.35 });
    this.material.onBeforeCompile = (shader) => {
      Object.assign(shader.uniforms, { grassTime: this.uniforms.time, grassFocus: this.uniforms.focus, grassRadius: this.uniforms.radius, grassGlow: this.uniforms.glow, grassPush: this.uniforms.push });
      shader.vertexShader = shader.vertexShader
        .replace('#include <common>', `#include <common>\nuniform float grassTime;\nuniform vec3 grassFocus;\nuniform float grassRadius;\nuniform vec4 grassPush[ ${MAX_PUSH} ];\nvarying float vGrassT;`)
        .replace('#include <begin_vertex>', `#include <begin_vertex>
vGrassT = uv.y;
vec4 gWorld = instanceMatrix * vec4( 0.0, 0.0, 0.0, 1.0 );
// Shrink clumps toward the ring's edge so new cells grow in instead of popping.
float gFade = 1.0 - smoothstep( grassRadius - 14.0, grassRadius, distance( gWorld.xz, grassFocus.xz ) );
transformed *= gFade;
float gWind = sin( grassTime * 1.7 + gWorld.x * 0.21 + gWorld.z * 0.17 ) + 0.4 * sin( grassTime * 3.1 + gWorld.x * 0.7 );
transformed.xz += vec2( 0.8, 0.5 ) * gWind * 0.12 * uv.y * uv.y;
// Blades lean away from whoever walks through them, tips most.
for ( int i = 0; i < ${MAX_PUSH}; i++ ) {
  vec4 p = grassPush[i];
  if ( p.z <= 0.0 ) continue;
  vec2 away = gWorld.xz - p.xy;
  float d = length( away );
  float k = 1.0 - smoothstep( p.z * 0.4, p.z, d );
  transformed.xz += normalize( away + 1e-4 ) * k * 0.55 * uv.y * uv.y;
  transformed.y -= k * 0.25 * uv.y;
}`);
      shader.fragmentShader = shader.fragmentShader
        .replace('#include <common>', '#include <common>\nuniform float grassGlow;\nvarying float vGrassT;')
        // Blades right in front of the lens dither away, so tall reeds never wall off the view of you.
        .replace('#include <clipping_planes_fragment>', `#include <clipping_planes_fragment>
float gNear = smoothstep( 1.0, 3.0, length( vViewPosition ) );
if ( gNear < fract( 52.9829189 * fract( dot( gl_FragCoord.xy, vec2( 0.06711056, 0.00583715 ) ) ) ) ) discard;`)
        // Dark at the root (ambient occlusion in the clump), lighter toward the tip.
        .replace('#include <color_fragment>', '#include <color_fragment>\nvec3 gTint = diffuseColor.rgb;\ndiffuseColor.rgb *= mix( 0.35, 1.15, vGrassT );')
        // Bioluminescent tips: the blade's own hue, brightened, glowing after dark.
        .replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\ntotalEmissiveRadiance += normalize( gTint + 1e-4 ) * pow( vGrassT, 5.0 ) * grassGlow;');
    };
    this.shardMat = new THREE.MeshStandardMaterial({ roughness: 0.15, metalness: 0.1, flatShading: true, emissive: 0xffffff, emissiveIntensity: 0.05 });
    // Instance colour tints the glow too, so each biome's shards light in their own colour.
    this.shardMat.onBeforeCompile = (shader) => {
      Object.assign(shader.uniforms, { shardGlow: this.uniforms.glow });
      shader.fragmentShader = shader.fragmentShader
        .replace('#include <common>', '#include <common>\nuniform float shardGlow;')
        .replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\ntotalEmissiveRadiance = diffuseColor.rgb * ( 0.08 + 0.9 * shardGlow );');
    };
  }

  /** Bodies moving through the cover this frame (up to MAX_PUSH): where they are and how wide they push. */
  setPushers(bodies: { x: number; z: number; r: number }[]): void {
    this.uniforms.push.value.forEach((v, i) => {
      const b = bodies[i];
      v.set(b?.x ?? 0, b?.z ?? 0, b?.r ?? 0, 0);
    });
  }

  /** Call every frame with the player's position; `daylight` is 0 (night) … 1 (day). */
  update(focus: THREE.Vector3, time: number, daylight: number): void {
    this.uniforms.time.value = time;
    this.uniforms.focus.value.copy(focus);
    this.uniforms.glow.value = 0.9 * (1 - daylight) ** 2;
    const cx = Math.floor(focus.x / CELL);
    const cz = Math.floor(focus.z / CELL);
    const want = new Map<string, boolean>();
    for (let dz = -RING; dz <= RING; dz++) for (let dx = -RING; dx <= RING; dx++) want.set(`${cx + dx},${cz + dz}`, Math.max(Math.abs(dx), Math.abs(dz)) === RING);
    for (const [key, cell] of this.cells) {
      // Gone from the ring, or moved between the dense inner cells and the sparse outer ring.
      if (want.get(key) === cell.outer) continue;
      this.drop(key);
    }
    // At most one cell built per frame keeps the cost of walking, building and terraforming spread out:
    // missing cells first, then one changed cell regrown.
    const missing = [...want].find(([key]) => !this.cells.has(key));
    if (missing) this.build(missing[0], missing[1]);
    else {
      const key = this.stale.values().next().value;
      if (key !== undefined) this.build(key, (this.cells.get(key) as Cell).outer);
    }
  }

  /** Grow the cell `key`, replacing what grew there before. */
  private build(key: string, outer: boolean): void {
    this.drop(key);
    const [x, z] = key.split(',').map(Number);
    const cell = { blades: this.buildBlades(x, z, outer), shards: this.buildShards(x, z), outer };
    this.cells.set(key, cell);
    if (cell.blades.count > 0) this.world.scene.add(cell.blades);
    if (cell.shards.count > 0) this.world.scene.add(cell.shards);
  }

  /** Grow `share` (0 … 1) of the full ground cover; live cells regrow over the next frames. */
  setDensity(share: number): void {
    if (share === this.density) return;
    this.density = share;
    this.regrow();
  }

  /** Regrow every live cell over the next frames (after a palette change). */
  regrow(): void {
    for (const key of this.cells.keys()) this.stale.add(key);
  }

  private drop(key: string): void {
    const cell = this.cells.get(key);
    if (!cell) return;
    for (const m of [cell.blades, cell.shards]) {
      this.world.scene.remove(m);
      m.dispose();
    }
    this.cells.delete(key);
    this.stale.delete(key);
  }

  /** Regrow cells overlapping an area (after terraforming or building), over the next frames. */
  invalidate(x: number, z: number, r: number): void {
    for (const key of [...this.cells.keys()]) {
      const [cx, cz] = key.split(',').map(Number);
      if (x + r < cx * CELL || x - r > (cx + 1) * CELL || z + r < cz * CELL || z - r > (cz + 1) * CELL) continue;
      this.stale.add(key);
    }
  }

  /** The outer ring is seen from further away: half the clumps do. */
  private buildBlades(cx: number, cz: number, outer: boolean): THREE.InstancedMesh {
    const rand = mulberry32((cx * 73856093) ^ (cz * 19349663));
    const max = Math.round(CELL * CELL * CLUMPS_PER_M2 * (outer ? 0.5 : 1) * this.density);
    const mesh = new THREE.InstancedMesh(this.geometry, this.material, max);
    mesh.receiveShadow = true;
    const m = new THREE.Matrix4();
    const q = new THREE.Quaternion();
    const up = new THREE.Vector3(0, 1, 0);
    const color = new THREE.Color();
    const held = { ...HELD_COVER, color: new THREE.Color(...signals.heldCover) };
    let n = 0;
    for (let i = 0; i < max; i++) {
      const x = (cx + rand()) * CELL;
      const z = (cz + rand()) * CELL;
      const keep = rand();
      const spin = rand() * Math.PI * 2;
      const size = 0.7 + rand() * 0.6;
      const shade = 0.8 + rand() * 0.35;
      const g = this.world.isHeld(x, z) ? held : BIOME_COVER[this.world.biome(x, z)];
      if (keep > g.density || this.world.inAcid(x, z) || this.blocked(x, z)) continue;
      q.setFromAxisAngle(up, spin);
      m.compose(new THREE.Vector3(x, this.world.height(x, z) - 0.05, z), q, new THREE.Vector3(size, size * g.height, size));
      mesh.setMatrixAt(n, m);
      mesh.setColorAt(n, color.copy(g.color).multiplyScalar(shade));
      n++;
    }
    return finish(mesh, n);
  }

  private buildShards(cx: number, cz: number): THREE.InstancedMesh {
    const rand = mulberry32((cx * 83492791) ^ (cz * 2971215073));
    const max = Math.round(CELL * CELL * SHARD_CLUSTERS_PER_M2);
    const mesh = new THREE.InstancedMesh(this.shardGeo, this.shardMat, max);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    const m = new THREE.Matrix4();
    const q = new THREE.Quaternion();
    const up = new THREE.Vector3(0, 1, 0);
    const color = new THREE.Color();
    let n = 0;
    for (let i = 0; i < max; i++) {
      const x = (cx + rand()) * CELL;
      const z = (cz + rand()) * CELL;
      const keep = rand();
      const spin = rand() * Math.PI * 2;
      const size = 0.6 + rand() * 1.1;
      const g = BIOME_COVER[this.world.biome(x, z)];
      if (keep > g.shards || this.world.inAcid(x, z) || this.blocked(x, z) || this.world.isHeld(x, z)) continue;
      q.setFromAxisAngle(up, spin);
      m.compose(new THREE.Vector3(x, this.world.height(x, z) - 0.05, z), q, new THREE.Vector3(size, size, size));
      mesh.setMatrixAt(n, m);
      mesh.setColorAt(n, color.copy(g.shard));
      n++;
    }
    return finish(mesh, n);
  }
}

function finish(mesh: THREE.InstancedMesh, n: number): THREE.InstancedMesh {
  mesh.count = n;
  mesh.instanceMatrix.needsUpdate = true;
  if (mesh.instanceColor) mesh.instanceColor.needsUpdate = true;
  // The whole cell, so frustum culling works on a sensible box.
  mesh.computeBoundingSphere();
  return mesh;
}
