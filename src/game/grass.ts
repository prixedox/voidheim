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
const CLUMPS_PER_M2 = 1.1;
const BLADES = 12;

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
    const fx = Math.cos(face) * 0.05;
    const fz = Math.sin(face) * 0.05;
    const lean = (rand() - 0.5) * 0.35;
    const h = 0.6 + rand() * 0.6;
    const base = pos.length / 3;
    // One triangle per blade (two root corners and a leaning tip): the grass budget is triangles.
    pos.push(ox - fx, 0, oz - fz, ox + fx, 0, oz + fz, ox + Math.cos(a) * lean, h, oz + Math.sin(a) * lean);
    uv.push(0, 0, 1, 0, 0.5, 1);
    idx.push(base, base + 1, base + 2);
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
  /** Live cells and whether each was built at outer-ring density. */
  private readonly cells = new Map<string, { mesh: THREE.InstancedMesh; outer: boolean }>();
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
    const want = new Map<string, boolean>();
    for (let dz = -RING; dz <= RING; dz++) for (let dx = -RING; dx <= RING; dx++) want.set(`${cx + dx},${cz + dz}`, Math.max(Math.abs(dx), Math.abs(dz)) === RING);
    for (const [key, cell] of this.cells) {
      // Gone from the ring, or moved between the dense inner cells and the sparse outer ring.
      if (want.get(key) === cell.outer) continue;
      this.drop(key);
    }
    // At most one new cell per frame keeps the cost of walking spread out.
    for (const [key, outer] of want) {
      if (this.cells.has(key)) continue;
      const [x, z] = key.split(',').map(Number);
      const mesh = this.buildCell(x, z, outer);
      this.cells.set(key, { mesh, outer });
      if (mesh.count > 0) this.world.scene.add(mesh);
      break;
    }
  }

  private drop(key: string): void {
    const cell = this.cells.get(key);
    if (!cell) return;
    this.world.scene.remove(cell.mesh);
    cell.mesh.dispose();
    this.cells.delete(key);
  }

  /** Regrow cells overlapping an area (after terraforming or building). */
  invalidate(x: number, z: number, r: number): void {
    for (const key of [...this.cells.keys()]) {
      const [cx, cz] = key.split(',').map(Number);
      if (x + r < cx * CELL || x - r > (cx + 1) * CELL || z + r < cz * CELL || z - r > (cz + 1) * CELL) continue;
      this.drop(key);
    }
  }

  /** The outer ring is seen from further away: half the clumps do. */
  private buildCell(cx: number, cz: number, outer: boolean): THREE.InstancedMesh {
    const rand = mulberry32((cx * 73856093) ^ (cz * 19349663));
    const max = Math.round(CELL * CELL * CLUMPS_PER_M2 * (outer ? 0.5 : 1));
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
