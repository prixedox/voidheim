// Instanced grass around the player: clumps of blades per 24 m cell, seeded per cell so they never shuffle,
// swaying in a shader wind and shrinking away at the edge of the ring so cells appear without popping.
import * as THREE from 'three';
import { mulberry32 } from '../sim/rng';
import type { Biome } from '../sim/terrain';
import type { World } from './world';

const CELL = 24;
/** Cells this far (in cells) from the player's cell carry grass: a 5×5 ring. */
const RING = 2;
const RADIUS = CELL * (RING + 0.5);
const CLUMPS_PER_M2 = 1.4;
const BLADES = 7;

/** Clump density and tip colour (linear) per biome; frost carries none. */
const BIOME_GRASS: Record<Biome, { density: number; color: THREE.Color; height: number }> = {
  plains: { density: 1, color: new THREE.Color(0.07, 0.15, 0.06), height: 0.6 },
  forest: { density: 0.45, color: new THREE.Color(0.1, 0.07, 0.15), height: 0.55 },
  marsh: { density: 0.75, color: new THREE.Color(0.1, 0.12, 0.04), height: 1.0 },
  frost: { density: 0, color: new THREE.Color(1, 1, 1), height: 0 },
  wastes: { density: 0.08, color: new THREE.Color(0.22, 0.15, 0.07), height: 0.45 },
  edge: { density: 0, color: new THREE.Color(1, 1, 1), height: 0 },
};

/** One clump: a few tapered, slightly bent blades. UV.y runs root (0) to tip (1) for the wind and gradient. */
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
    const lean = (rand() - 0.5) * 0.35;
    const h = 0.6 + rand() * 0.6;
    const base = pos.length / 3;
    // Three segments; width tapers to a point at the tip.
    for (let s = 0; s <= 3; s++) {
      const t = s / 3;
      const w = 1 - t;
      const bend = lean * t * t;
      pos.push(ox - fx * w + Math.cos(a) * bend, h * t, oz - fz * w + Math.sin(a) * bend);
      pos.push(ox + fx * w + Math.cos(a) * bend, h * t, oz + fz * w + Math.sin(a) * bend);
      uv.push(0, t, 1, t);
    }
    for (let s = 0; s < 3; s++) {
      const i = base + s * 2;
      idx.push(i, i + 1, i + 2, i + 1, i + 3, i + 2);
    }
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  // Normals point up: grass lit like the ground it grows from, never black on its back side.
  geo.setAttribute('normal', new THREE.Float32BufferAttribute(new Array(pos.length / 3).fill([0, 1, 0]).flat(), 3));
  geo.setIndex(idx);
  return geo;
}

export class Grass {
  private readonly geometry = clumpGeometry();
  private readonly material: THREE.MeshStandardMaterial;
  private readonly cells = new Map<string, THREE.InstancedMesh>();
  private readonly uniforms = { time: { value: 0 }, focus: { value: new THREE.Vector3() }, radius: { value: RADIUS - 6 } };

  constructor(
    private readonly world: World,
    /** Places grass must not grow: acid, paving, under buildings. */
    private readonly blocked: (x: number, z: number) => boolean,
  ) {
    // Matte: blades scatter light, they don't mirror the sky.
    this.material = new THREE.MeshStandardMaterial({ roughness: 1, metalness: 0, side: THREE.DoubleSide, envMapIntensity: 0.35 });
    this.material.onBeforeCompile = (shader) => {
      Object.assign(shader.uniforms, { grassTime: this.uniforms.time, grassFocus: this.uniforms.focus, grassRadius: this.uniforms.radius });
      shader.vertexShader = shader.vertexShader
        .replace('#include <common>', '#include <common>\nuniform float grassTime;\nuniform vec3 grassFocus;\nuniform float grassRadius;\nvarying float vGrassT;')
        .replace('#include <begin_vertex>', `#include <begin_vertex>
vGrassT = uv.y;
vec4 gWorld = instanceMatrix * vec4( 0.0, 0.0, 0.0, 1.0 );
// Shrink clumps toward the ring's edge so new cells grow in instead of popping.
float gFade = 1.0 - smoothstep( grassRadius - 14.0, grassRadius, distance( gWorld.xz, grassFocus.xz ) );
transformed *= gFade;
float gWind = sin( grassTime * 1.7 + gWorld.x * 0.21 + gWorld.z * 0.17 ) + 0.4 * sin( grassTime * 3.1 + gWorld.x * 0.7 );
transformed.xz += vec2( 0.8, 0.5 ) * gWind * 0.12 * uv.y * uv.y;`);
      shader.fragmentShader = shader.fragmentShader
        .replace('#include <common>', '#include <common>\nvarying float vGrassT;')
        // Dark at the root (ambient occlusion in the clump), lighter toward the tip.
        .replace('#include <color_fragment>', '#include <color_fragment>\ndiffuseColor.rgb *= mix( 0.35, 1.15, vGrassT );');
    };
  }

  /** Call every frame with the player's position. */
  update(focus: THREE.Vector3, time: number): void {
    this.uniforms.time.value = time;
    this.uniforms.focus.value.copy(focus);
    const cx = Math.floor(focus.x / CELL);
    const cz = Math.floor(focus.z / CELL);
    const want = new Set<string>();
    for (let dz = -RING; dz <= RING; dz++) for (let dx = -RING; dx <= RING; dx++) want.add(`${cx + dx},${cz + dz}`);
    for (const [key, mesh] of this.cells) {
      if (want.has(key)) continue;
      this.world.scene.remove(mesh);
      mesh.dispose();
      this.cells.delete(key);
    }
    // At most one new cell per frame keeps the cost of walking spread out.
    for (const key of want) {
      if (this.cells.has(key)) continue;
      const [x, z] = key.split(',').map(Number);
      const mesh = this.buildCell(x, z);
      this.cells.set(key, mesh);
      if (mesh.count > 0) this.world.scene.add(mesh);
      break;
    }
  }

  /** Regrow cells overlapping an area (after terraforming or building). */
  invalidate(x: number, z: number, r: number): void {
    for (const [key, mesh] of this.cells) {
      const [cx, cz] = key.split(',').map(Number);
      if (x + r < cx * CELL || x - r > (cx + 1) * CELL || z + r < cz * CELL || z - r > (cz + 1) * CELL) continue;
      this.world.scene.remove(mesh);
      mesh.dispose();
      this.cells.delete(key);
    }
  }

  private buildCell(cx: number, cz: number): THREE.InstancedMesh {
    const rand = mulberry32((cx * 73856093) ^ (cz * 19349663));
    const max = Math.round(CELL * CELL * CLUMPS_PER_M2);
    const mesh = new THREE.InstancedMesh(this.geometry, this.material, max);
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
      const size = 0.7 + rand() * 0.6;
      const shade = 0.8 + rand() * 0.35;
      const biome = this.world.biome(x, z);
      const g = BIOME_GRASS[biome];
      if (keep > g.density || this.world.inAcid(x, z) || this.blocked(x, z)) continue;
      q.setFromAxisAngle(up, spin);
      m.compose(new THREE.Vector3(x, this.world.height(x, z) - 0.05, z), q, new THREE.Vector3(size, size * g.height, size));
      mesh.setMatrixAt(n, m);
      mesh.setColorAt(n, color.copy(g.color).multiplyScalar(shade));
      n++;
    }
    mesh.count = n;
    mesh.instanceMatrix.needsUpdate = true;
    if (mesh.instanceColor) mesh.instanceColor.needsUpdate = true;
    // The whole cell, so frustum culling works on a sensible box.
    mesh.computeBoundingSphere();
    return mesh;
  }
}
