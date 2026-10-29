// The ground, streamed: a quadtree of square tiles over the world, each a 32-cell grid. Near you the tree
// splits down to tiles whose vertices sit on the terrain-edit grid; far away a few big coarse tiles cover
// the land. Tiles are sampled in workers; until a finer set is ready the coarser tile it replaces stays up,
// so the ground never has holes. Skirts hang from every tile's rim to hide the steps between levels.
import * as THREE from 'three';
import { deltaAt, EDIT_STEP, vertexKey, type TerrainEdits } from '../sim/terraform';
import { GRID_HALF } from '../sim/terrain';
import { sampleTile, type TileSample } from './terrainsample';

/** Cells per tile side. */
const CELLS = 32;
const N = CELLS + 1;
/** The finest tiles put a vertex on every edit-grid point. */
const LEAF_SIZE = CELLS * EDIT_STEP;
/** Depth of the finest tiles below the root, the smallest whole tree that spans the world. */
const MAX_DEPTH = Math.ceil(Math.log2((GRID_HALF * 2) / LEAF_SIZE));
const ROOT_SIZE = LEAF_SIZE * 2 ** MAX_DEPTH;
/** A tile splits while you're within this many of its widths of its centre. */
const SPLIT = 1.25;
/** Tiles at once in the workers. */
const IN_FLIGHT = 4;
/** Ground drawn past the world's edge, under the void wall (metres). */
const EDGE_MARGIN = 80;
/** Seconds a tile can go unseen before it's freed. */
const KEEP = 30;

interface Tile {
  key: string;
  depth: number;
  ix: number;
  iz: number;
  x0: number;
  z0: number;
  step: number;
  base: TileSample;
  mesh: THREE.Mesh;
  lastShown: number;
}

const keyOf = (depth: number, ix: number, iz: number) => `${depth}:${ix}:${iz}`;

/** Grid triangles of one tile, without its skirt. */
const GRID_INDEX: number[] = [];
for (let j = 0; j < CELLS; j++) {
  for (let i = 0; i < CELLS; i++) {
    const a = j * N + i;
    GRID_INDEX.push(a, a + N, a + 1, a + 1, a + N, a + N + 1);
  }
}

/** Edited ground has bumps the height field doesn't know: light it from its own shape (grid only). */
function gridNormals(gridPositions: Float32Array): Float32Array {
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.BufferAttribute(gridPositions.slice(), 3));
  g.setIndex(GRID_INDEX);
  g.computeVertexNormals();
  return g.attributes.normal.array as Float32Array;
}

export class TerrainField {
  private readonly tiles = new Map<string, Tile>();
  private readonly pending = new Set<string>();
  private readonly queue: { key: string; depth: number; ix: number; iz: number }[] = [];
  private readonly workers: Worker[] = [];
  private readonly jobs = new Map<number, { key: string; depth: number; ix: number; iz: number }>();
  private nextJob = 0;
  private busy = 0;
  private clock = 0;
  private edits: TerrainEdits;

  constructor(
    private readonly scene: THREE.Scene,
    private readonly seed: number,
    private readonly material: THREE.Material,
    edits: TerrainEdits,
    /** The world's radius: ground further out than this (and a margin) isn't drawn. */
    private readonly radius: number,
  ) {
    this.edits = edits;
    for (let i = 0; i < 2; i++) {
      const w = new Worker(new URL('./terrain.worker.ts', import.meta.url), { type: 'module' });
      w.onmessage = (e: MessageEvent<TileSample & { id: number }>) => this.arrived(e.data);
      w.onerror = (e) => {
        throw new Error(`Terrain worker failed: ${e.message}`);
      };
      this.workers.push(w);
    }
    // The root is built here, at once, so there is always ground to stand on.
    const root = { key: keyOf(0, 0, 0), depth: 0, ix: 0, iz: 0 };
    this.build(root, sampleTile({ seed, ...this.place(root) }));
  }

  /** Corner and spacing of a tile; the root's corner is the grid's (-GRID_HALF, -GRID_HALF). */
  private place(t: { depth: number; ix: number; iz: number }): { x0: number; z0: number; step: number; n: number } {
    const size = ROOT_SIZE / 2 ** t.depth;
    return { x0: -GRID_HALF + t.ix * size, z0: -GRID_HALF + t.iz * size, step: size / CELLS, n: N };
  }

  /** Show the tiles that cover the world as seen from `focus`, and ask for the ones it needs next. */
  update(dt: number, focus: THREE.Vector3): void {
    this.clock += dt;
    const shown = new Set<Tile>();
    this.cover(0, 0, 0, focus, shown);
    for (const t of this.tiles.values()) {
      t.mesh.visible = shown.has(t);
      if (t.mesh.visible) t.lastShown = this.clock;
      else if (t.depth > 0 && this.clock - t.lastShown > KEEP) this.free(t);
    }
    // Nearest first: the ground under you matters more than the far hills.
    this.queue.sort((a, b) => this.distance(a, focus) - this.distance(b, focus));
    while (this.busy < IN_FLIGHT && this.queue.length) this.send(this.queue.shift() as (typeof this.queue)[number]);
  }

  private distance(t: { depth: number; ix: number; iz: number }, focus: THREE.Vector3): number {
    const p = this.place(t);
    const half = (p.step * CELLS) / 2;
    return Math.hypot(p.x0 + half - focus.x, p.z0 + half - focus.z);
  }

  /** Fill `shown` with tiles covering this node; false if nothing ready covers it yet. */
  private cover(depth: number, ix: number, iz: number, focus: THREE.Vector3, shown: Set<Tile>): boolean {
    const p = this.place({ depth, ix, iz });
    const size = p.step * CELLS;
    // Wholly beyond the world's edge (and the void wall just past it): nothing to draw.
    const nx = Math.max(p.x0, Math.min(0, p.x0 + size));
    const nz = Math.max(p.z0, Math.min(0, p.z0 + size));
    if (p.x0 >= GRID_HALF || p.z0 >= GRID_HALF || Math.hypot(nx, nz) > this.radius + EDGE_MARGIN) return true;
    const self = this.tiles.get(keyOf(depth, ix, iz));
    const near = Math.hypot(p.x0 + size / 2 - focus.x, p.z0 + size / 2 - focus.z) < size * SPLIT;
    if (near && depth < MAX_DEPTH) {
      const kids: Set<Tile> = new Set();
      let all = true;
      for (const [dx, dz] of [[0, 0], [1, 0], [0, 1], [1, 1]]) {
        if (!this.cover(depth + 1, ix * 2 + dx, iz * 2 + dz, focus, kids)) all = false;
      }
      if (all) {
        for (const k of kids) shown.add(k);
        return true;
      }
    }
    if (self) {
      shown.add(self);
      return true;
    }
    this.request(depth, ix, iz);
    return false;
  }

  private request(depth: number, ix: number, iz: number): void {
    const key = keyOf(depth, ix, iz);
    if (this.pending.has(key)) return;
    this.pending.add(key);
    this.queue.push({ key, depth, ix, iz });
  }

  private send(t: { key: string; depth: number; ix: number; iz: number }): void {
    const id = this.nextJob++;
    this.jobs.set(id, t);
    this.busy++;
    this.workers[id % this.workers.length].postMessage({ id, seed: this.seed, ...this.place(t) });
  }

  private arrived(data: TileSample & { id: number }): void {
    const job = this.jobs.get(data.id);
    if (!job) throw new Error(`Terrain worker answered job ${data.id}, which was never asked for`);
    this.jobs.delete(data.id);
    this.busy--;
    this.pending.delete(job.key);
    this.build(job, data);
  }

  private build(t: { key: string; depth: number; ix: number; iz: number }, base: TileSample): void {
    const p = this.place(t);
    const mesh = new THREE.Mesh(this.geometry(p.x0, p.z0, p.step, base), this.material);
    mesh.receiveShadow = true;
    mesh.visible = false;
    this.scene.add(mesh);
    this.tiles.set(t.key, { key: t.key, depth: t.depth, ix: t.ix, iz: t.iz, x0: p.x0, z0: p.z0, step: p.step, base, mesh, lastShown: this.clock });
  }

  /** A tile's grid with the edits applied, and a skirt hanging from its rim. */
  private geometry(x0: number, z0: number, step: number, base: TileSample): THREE.BufferGeometry {
    const rim = 4 * CELLS;
    const total = N * N + rim;
    const position = new Float32Array(total * 3);
    const normal = new Float32Array(total * 3);
    const color = new Float32Array(total * 3);
    const weights = new Float32Array(total * 4);
    const acid = new Float32Array(total);
    const paved = new Float32Array(total);
    const uv = new Float32Array(total * 2);
    let edited = false;
    const stride = Math.round(step / EDIT_STEP);
    const gx0 = Math.round((x0 + GRID_HALF) / EDIT_STEP);
    const gz0 = Math.round((z0 + GRID_HALF) / EDIT_STEP);
    for (let j = 0; j < N; j++) {
      for (let i = 0; i < N; i++) {
        const v = j * N + i;
        const x = x0 + i * step;
        const z = z0 + j * step;
        const d = deltaAt(this.edits, x, z);
        if (d !== 0) edited = true;
        position.set([x, base.heights[v] + d, z], v * 3);
        paved[v] = this.edits.paved.has(vertexKey(gx0 + i * stride, gz0 + j * stride)) ? 1 : 0;
      }
    }
    if (edited) normal.set(gridNormals(position.subarray(0, N * N * 3)));
    else normal.set(base.normals);
    color.set(base.colors);
    weights.set(base.weights);
    acid.set(base.acid);
    // The skirt: the rim's vertices again, dropped a little more than the coarsest step can differ.
    const drop = step * 1.5 + 1;
    const ring: number[] = [];
    for (let i = 0; i < CELLS; i++) ring.push(i);
    for (let j = 0; j < CELLS; j++) ring.push(j * N + CELLS);
    for (let i = CELLS; i > 0; i--) ring.push(CELLS * N + i);
    for (let j = CELLS; j > 0; j--) ring.push(j * N);
    ring.forEach((src, k) => {
      const v = N * N + k;
      position.set([position[src * 3], position[src * 3 + 1] - drop, position[src * 3 + 2]], v * 3);
      normal.set(normal.subarray(src * 3, src * 3 + 3), v * 3);
      color.set(color.subarray(src * 3, src * 3 + 3), v * 3);
      weights.set(weights.subarray(src * 4, src * 4 + 4), v * 4);
      acid[v] = acid[src];
      paved[v] = paved[src];
    });
    for (let v = 0; v < total; v++) uv.set([(position[v * 3] + GRID_HALF) / (GRID_HALF * 2), 1 - (position[v * 3 + 2] + GRID_HALF) / (GRID_HALF * 2)], v * 2);
    const index = [...GRID_INDEX];
    // Skirt quads: each rim edge down to its dropped copy, both windings so it shows from either side.
    for (let k = 0; k < rim; k++) {
      const a = ring[k];
      const b = ring[(k + 1) % rim];
      const a2 = N * N + k;
      const b2 = N * N + ((k + 1) % rim);
      index.push(a, a2, b, b, a2, b2, a, b, a2, b, b2, a2);
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(position, 3));
    geo.setAttribute('normal', new THREE.BufferAttribute(normal, 3));
    geo.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
    geo.setAttribute('color', new THREE.BufferAttribute(color, 3));
    geo.setAttribute('biomeWeights', new THREE.BufferAttribute(weights, 4));
    geo.setAttribute('acid', new THREE.BufferAttribute(acid, 1));
    geo.setAttribute('paved', new THREE.BufferAttribute(paved, 1));
    geo.setIndex(index);
    geo.computeBoundingSphere();
    return geo;
  }

  /** New edits: rebuild the tiles that overlap the changed area from their kept samples (no resampling). */
  setEdits(edits: TerrainEdits, area: { x0: number; z0: number; x1: number; z1: number }): void {
    this.edits = edits;
    for (const t of this.tiles.values()) {
      const size = t.step * CELLS;
      if (t.x0 > area.x1 || t.z0 > area.z1 || t.x0 + size < area.x0 || t.z0 + size < area.z0) continue;
      t.mesh.geometry.dispose();
      t.mesh.geometry = this.geometry(t.x0, t.z0, t.step, t.base);
    }
  }

  private free(t: Tile): void {
    this.scene.remove(t.mesh);
    t.mesh.geometry.dispose();
    this.tiles.delete(t.key);
  }
}
