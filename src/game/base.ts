// The player's built structures: placement heights, collision, O2 bubbles, fabricator range.
import * as THREE from 'three';
import {
  CRAFT_RADIUS, GENERATOR_RADIUS, GRID, pieceHalfExtents, POD_O2_RADIUS, type PlacedPiece,
} from '../sim/build';
import { makePiece } from './models';
import type { World } from './world';

/** Crash pod body, its built-in fabricator, and its O2 tank. */
export const POD_COLLIDERS = [
  { x: 0, z: 0, r: 2.3 },
  { x: 2.8, z: 1.5, r: 0.85 },
  { x: -2.6, z: 1.4, r: 0.6 },
];

export interface BuiltPiece {
  data: PlacedPiece;
  obj: THREE.Group;
}

export class Base {
  readonly pieces: BuiltPiece[] = [];

  constructor(private readonly world: World) {
    world.scene.add(makeBubble(POD_O2_RADIUS));
  }

  add(data: PlacedPiece): BuiltPiece {
    const obj = makePiece(data.kind);
    obj.position.set(data.x, this.supportHeight(data), data.z);
    obj.rotation.y = (data.rot * Math.PI) / 2;
    if (data.kind === 'generator') obj.add(makeBubble(GENERATOR_RADIUS));
    this.world.scene.add(obj);
    const piece = { data, obj };
    this.pieces.push(piece);
    return piece;
  }

  remove(p: BuiltPiece): void {
    this.world.scene.remove(p.obj);
    this.pieces.splice(this.pieces.indexOf(p), 1);
  }

  generators(): BuiltPiece[] {
    return this.pieces.filter((p) => p.data.kind === 'generator');
  }

  isBreathable(x: number, z: number): boolean {
    if (Math.hypot(x, z) < POD_O2_RADIUS) return true;
    return this.generators().some((g) => Math.hypot(x - g.data.x, z - g.data.z) < GENERATOR_RADIUS);
  }

  nearFabricator(x: number, z: number): boolean {
    const podFab = POD_COLLIDERS[1];
    if (Math.hypot(x - podFab.x, z - podFab.z) < CRAFT_RADIUS) return true;
    return this.pieces.some((p) => p.data.kind === 'fabricator' && Math.hypot(x - p.data.x, z - p.data.z) < CRAFT_RADIUS);
  }

  private floorTopAt(x: number, z: number, feetY: number): number {
    let top = -Infinity;
    for (const p of this.pieces) {
      if (p.data.kind !== 'floor') continue;
      if (Math.abs(x - p.data.x) > GRID / 2 || Math.abs(z - p.data.z) > GRID / 2) continue;
      const t = p.obj.position.y + 0.2;
      // Only step up onto a floor from slightly below; otherwise you are under it.
      if (feetY >= t - 0.7) top = Math.max(top, t);
    }
    return top;
  }

  groundHeight(x: number, z: number, feetY: number): number {
    return Math.max(this.world.height(x, z), this.floorTopAt(x, z, feetY));
  }

  /** Height a new piece should sit at: on a floor if one is there, else on the lowest terrain under it. */
  supportHeight(p: PlacedPiece): number {
    const floor = this.floorTopAt(p.x, p.z, Infinity);
    const h = (dx: number, dz: number) => this.world.height(p.x + dx, p.z + dz);
    const half = GRID / 2;
    if (p.kind === 'floor') return Math.max(h(-half, -half), h(half, -half), h(-half, half), h(half, half), h(0, 0)) - 0.05;
    if (p.kind === 'wall') {
      const ends = p.rot % 2 === 0 ? [h(-half, 0), h(half, 0)] : [h(0, -half), h(0, half)];
      return Math.max(floor, Math.min(...ends));
    }
    return Math.max(floor, h(0, 0));
  }

  resolveCollision(x: number, z: number, radius: number): { x: number; z: number } {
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
      const ext = pieceHalfExtents(p.data);
      if (!ext) continue;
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
}

function makeBubble(radius: number): THREE.Mesh {
  return new THREE.Mesh(
    new THREE.SphereGeometry(radius, 24, 12, 0, Math.PI * 2, 0, Math.PI / 2),
    new THREE.MeshBasicMaterial({ color: 0x40d8ff, transparent: true, opacity: 0.07, side: THREE.DoubleSide, depthWrite: false }),
  );
}
