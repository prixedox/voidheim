// The player's built structures: placement heights, stacking, collision, doors, damage, O2 bubbles.
import * as THREE from 'three';
import {
  bordersCell, CRAFT_RADIUS, damagePiece, GENERATOR_RADIUS, GRID, pieceHalfExtents, PIECES, POD_O2_RADIUS,
  rampHeightAt, samePlacement, WALL_HEIGHT, type PlacedPiece,
} from '../sim/build';
import { disposeGeometry, makePiece } from './models';
import type { World } from './world';

/** Crash pod body, its built-in fabricator, and its O2 tank. */
export const POD_COLLIDERS = [
  { x: 0, z: 0, r: 2.3 },
  { x: 2.8, z: 1.5, r: 0.85 },
  { x: -2.6, z: 1.4, r: 0.6 },
];

/** How far above your feet you can step (onto floors, ramps) or build (upper floors). */
const STEP_UP = 0.7;
const FLOOR_THICKNESS = 0.2;
const BODY_HEIGHT = 1.8;

export interface BuiltPiece {
  data: PlacedPiece;
  obj: THREE.Group;
  hp: number;
  open: boolean;
}

export class Base {
  readonly pieces: BuiltPiece[] = [];

  constructor(private readonly world: World) {
    world.scene.add(makeBubble(POD_O2_RADIUS));
  }

  /** `y` is the build height; pass null to place at ground level (v1 saves). */
  add(data: PlacedPiece, hp: number, y: number | null): BuiltPiece {
    const obj = makePiece(data.kind);
    const groundFeet = this.world.height(data.x, data.z) + 0.5;
    obj.position.set(data.x, y ?? this.supportHeight(data, groundFeet), data.z);
    obj.rotation.y = (data.rot * Math.PI) / 2;
    if (data.kind === 'generator') obj.add(makeBubble(GENERATOR_RADIUS));
    this.world.scene.add(obj);
    const piece: BuiltPiece = { data, obj, hp, open: false };
    this.pieces.push(piece);
    return piece;
  }

  remove(p: BuiltPiece): void {
    const i = this.pieces.indexOf(p);
    if (i < 0) return;
    this.pieces.splice(i, 1);
    // Creatures may still hold a reference mid-bite; zero HP marks it gone for them.
    p.hp = 0;
    this.world.scene.remove(p.obj);
    disposeGeometry(p.obj);
  }

  /** Returns true if the piece was destroyed. */
  damage(p: BuiltPiece, amount: number): boolean {
    if (!this.pieces.includes(p)) return false;
    p.hp = damagePiece(p.hp, amount);
    p.obj.position.x = p.data.x + (Math.random() - 0.5) * 0.08;
    if (p.hp > 0) return false;
    this.remove(p);
    return true;
  }

  toggleDoor(p: BuiltPiece): void {
    p.open = !p.open;
    const panel = p.obj.getObjectByName('panel');
    if (!panel) throw new Error('door model has no "panel" child');
    panel.rotation.y = p.open ? -Math.PI / 2 : 0;
  }

  /** Same slot at (roughly) the same height is taken. */
  occupied(p: PlacedPiece, y: number): boolean {
    return this.pieces.some((b) => samePlacement(b.data, p) && Math.abs(b.obj.position.y - y) < 1);
  }

  nearest(x: number, z: number, maxDist: number, filter: (p: BuiltPiece) => boolean = () => true): BuiltPiece | null {
    let best: BuiltPiece | null = null;
    let bestD = maxDist;
    for (const p of this.pieces) {
      if (!filter(p)) continue;
      const d = Math.hypot(p.data.x - x, p.data.z - z);
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    }
    return best;
  }

  generators(): BuiltPiece[] {
    return this.pieces.filter((p) => p.data.kind === 'generator');
  }

  isBreathable(x: number, z: number): boolean {
    return Math.hypot(x, z) < POD_O2_RADIUS || this.inGeneratorBubble(x, z);
  }

  inGeneratorBubble(x: number, z: number): boolean {
    return this.generators().some((g) => Math.hypot(x - g.data.x, z - g.data.z) < GENERATOR_RADIUS);
  }

  nearFabricator(x: number, z: number): boolean {
    const podFab = POD_COLLIDERS[1];
    if (Math.hypot(x - podFab.x, z - podFab.z) < CRAFT_RADIUS) return true;
    return this.pieces.some((p) => p.data.kind === 'fabricator' && Math.hypot(x - p.data.x, z - p.data.z) < CRAFT_RADIUS);
  }

  /** Highest walkable surface from floors/ramps at (x, z) reachable from feet height `feetY`. */
  private builtSurfaceAt(x: number, z: number, feetY: number): number {
    let top = -Infinity;
    for (const p of this.pieces) {
      let t: number | null = null;
      if (p.data.kind === 'floor') {
        if (Math.abs(x - p.data.x) <= GRID / 2 && Math.abs(z - p.data.z) <= GRID / 2) t = p.obj.position.y + FLOOR_THICKNESS;
      } else if (p.data.kind === 'ramp') {
        t = rampHeightAt(p.data, p.obj.position.y, x, z);
      }
      // Only step up from slightly below; otherwise you are underneath it.
      if (t !== null && feetY >= t - STEP_UP) top = Math.max(top, t);
    }
    return top;
  }

  groundHeight(x: number, z: number, feetY: number): number {
    return Math.max(this.world.height(x, z), this.builtSurfaceAt(x, z, feetY));
  }

  /**
   * Height a new piece sits at when the builder's feet are at `feetY`.
   * You build on the level you stand on: floors go on top of bordering walls (or next to an
   * existing upper floor) only when that level is within reach of your feet.
   */
  supportHeight(p: PlacedPiece, feetY: number): number {
    const h = (dx: number, dz: number) => this.world.height(p.x + dx, p.z + dz);
    const half = GRID / 2;
    const surface = this.builtSurfaceAt(p.x, p.z, feetY);
    if (p.kind === 'floor') {
      const ground = Math.max(h(-half, -half), h(half, -half), h(-half, half), h(half, half), h(0, 0)) - 0.05;
      const levels: number[] = [];
      for (const b of this.pieces) {
        if (bordersCell(b.data, p.x, p.z)) levels.push(b.obj.position.y + WALL_HEIGHT);
        const neighbour = b.data.kind === 'floor' && Math.abs(b.data.x - p.x) + Math.abs(b.data.z - p.z) === GRID;
        if (neighbour && b.obj.position.y > this.world.height(b.data.x, b.data.z) + 1) levels.push(b.obj.position.y);
      }
      const reachable = levels.filter((l) => l > ground + 1 && l <= feetY + STEP_UP + FLOOR_THICKNESS);
      return reachable.length ? Math.max(...reachable) : ground;
    }
    if (p.kind === 'wall' || p.kind === 'door') {
      const ends = p.rot % 2 === 0 ? [h(-half, 0), h(half, 0)] : [h(0, -half), h(0, half)];
      return Math.max(surface, Math.min(...ends));
    }
    if (p.kind === 'ramp') return Math.max(surface, Math.min(h(-half, -half), h(half, -half), h(-half, half), h(half, half)));
    return Math.max(surface, h(0, 0));
  }

  /** Push a body of `radius` standing at feet height `feetY` out of solid pieces at its height. */
  resolveCollision(x: number, z: number, radius: number, feetY: number): { x: number; z: number } {
    let px = x;
    let pz = z;
    for (const c of POD_COLLIDERS) {
      const dx = px - c.x;
      const dz = pz - c.z;
      const d = Math.hypot(dx, dz);
      const min = c.r + radius;
      if (d < min && d > 1e-6) {
        px = c.x + (dx / d) * min;
        pz = c.z + (dz / d) * min;
      }
    }
    for (const p of this.pieces) {
      if (p.open) continue;
      const ext = pieceHalfExtents(p.data);
      if (!ext) continue;
      const bottom = p.obj.position.y;
      if (feetY + BODY_HEIGHT <= bottom + 0.1 || feetY >= bottom + WALL_HEIGHT - 0.3) continue;
      const cx = THREE.MathUtils.clamp(px, p.data.x - ext.hx, p.data.x + ext.hx);
      const cz = THREE.MathUtils.clamp(pz, p.data.z - ext.hz, p.data.z + ext.hz);
      const dx = px - cx;
      const dz = pz - cz;
      const d = Math.hypot(dx, dz);
      if (d >= radius) continue;
      if (d > 1e-6) {
        px = cx + (dx / d) * radius;
        pz = cz + (dz / d) * radius;
      } else {
        // Centre is inside the box: push out along the shallowest axis.
        const ox = ext.hx - Math.abs(px - p.data.x) + radius;
        const oz = ext.hz - Math.abs(pz - p.data.z) + radius;
        if (ox < oz) px += Math.sign(px - p.data.x || 1) * ox;
        else pz += Math.sign(pz - p.data.z || 1) * oz;
      }
    }
    return { x: px, z: pz };
  }

  maxHp(p: BuiltPiece): number {
    return PIECES[p.data.kind].maxHp;
  }
}

function makeBubble(radius: number): THREE.Mesh {
  return new THREE.Mesh(
    new THREE.SphereGeometry(radius, 24, 12, 0, Math.PI * 2, 0, Math.PI / 2),
    new THREE.MeshBasicMaterial({ color: 0x40d8ff, transparent: true, opacity: 0.07, side: THREE.DoubleSide, depthWrite: false }),
  );
}
