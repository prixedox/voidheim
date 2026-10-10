// Buildable base pieces. Pure.
import type { Cost } from './items';

export const GRID = 2;
export const WALL_HEIGHT = 2.6;

export const PIECES = {
  floor: { name: 'Floor Plate', cost: { regolith: 2 } as Cost, maxHp: 100 },
  wall: { name: 'Hull Wall', cost: { regolith: 3, biomass: 1 } as Cost, maxHp: 200 },
  door: { name: 'Hatch Door', cost: { regolith: 2, ferrite: 1 } as Cost, maxHp: 150 },
  ramp: { name: 'Ramp', cost: { regolith: 4 } as Cost, maxHp: 120 },
  generator: { name: 'O2 Generator', cost: { ferrite: 4, biomass: 6 } as Cost, maxHp: 150 },
  fabricator: { name: 'Fabricator', cost: { regolith: 6, biomass: 4 } as Cost, maxHp: 150 },
} as const;

export type PieceKind = keyof typeof PIECES;
export const PIECE_ORDER: PieceKind[] = ['floor', 'wall', 'door', 'ramp', 'generator', 'fabricator'];

export interface PlacedPiece {
  kind: PieceKind;
  x: number;
  z: number;
  /** Quarter turns, 0..3. */
  rot: number;
}

/** Breathable radius around an O2 generator (the crash pod uses POD_O2_RADIUS). */
export const GENERATOR_RADIUS = 12;
export const POD_O2_RADIUS = 14;
/** Crafting requires standing this close to a fabricator (or the crash pod). */
export const CRAFT_RADIUS = 6;

const onEdge = (k: PieceKind) => k === 'wall' || k === 'door';

/**
 * Snap a world point to the build grid. Walls and doors sit on cell edges so they line up
 * with floor plate borders; everything else sits on cell centres.
 */
export function snapPiece(kind: PieceKind, x: number, z: number, rot: number): PlacedPiece {
  const r = ((rot % 4) + 4) % 4;
  if (!onEdge(kind)) {
    return { kind, x: (Math.floor(x / GRID) + 0.5) * GRID, z: (Math.floor(z / GRID) + 0.5) * GRID, rot: r };
  }
  // Along X (rot 0/2) the piece lies on a horizontal edge: centre x, edge z.
  if (r % 2 === 0) return { kind, x: (Math.floor(x / GRID) + 0.5) * GRID, z: Math.round(z / GRID) * GRID, rot: r };
  return { kind, x: Math.round(x / GRID) * GRID, z: (Math.floor(z / GRID) + 0.5) * GRID, rot: r };
}

export function samePlacement(a: PlacedPiece, b: PlacedPiece): boolean {
  const sameSlot = (k: PieceKind) => (onEdge(k) ? 'edge' : k === 'floor' || k === 'ramp' ? 'cell' : 'machine');
  return sameSlot(a.kind) === sameSlot(b.kind) && a.x === b.x && a.z === b.z && (!onEdge(a.kind) || a.rot % 2 === b.rot % 2);
}

/**
 * Axis-aligned half extents for collision, or null for walkable pieces.
 * Doors report their closed extents; the caller skips open doors.
 */
export function pieceHalfExtents(p: PlacedPiece): { hx: number; hz: number } | null {
  switch (p.kind) {
    case 'floor':
    case 'ramp':
      return null;
    case 'wall':
    case 'door':
      return p.rot % 2 === 0 ? { hx: GRID / 2, hz: 0.15 } : { hx: 0.15, hz: GRID / 2 };
    case 'generator':
    case 'fabricator':
      return { hx: 0.6, hz: 0.6 };
  }
}

/** True if wall/door `edge` lies on one of the four borders of the cell centred at (cx, cz). */
export function bordersCell(edge: PlacedPiece, cx: number, cz: number): boolean {
  if (!onEdge(edge.kind)) return false;
  const h = GRID / 2;
  if (edge.rot % 2 === 0) return edge.x === cx && Math.abs(Math.abs(edge.z - cz) - h) < 1e-9;
  return edge.z === cz && Math.abs(Math.abs(edge.x - cx) - h) < 1e-9;
}

/**
 * Walking height on a ramp whose low edge sits at `baseY`, or null outside its footprint.
 * The ramp climbs WALL_HEIGHT toward direction (sin(rot·90°), cos(rot·90°)).
 */
export function rampHeightAt(ramp: PlacedPiece, baseY: number, x: number, z: number): number | null {
  const h = GRID / 2;
  if (Math.abs(x - ramp.x) > h || Math.abs(z - ramp.z) > h) return null;
  const a = (ramp.rot * Math.PI) / 2;
  const along = (x - ramp.x) * Math.round(Math.sin(a)) + (z - ramp.z) * Math.round(Math.cos(a));
  return baseY + ((along + h) / GRID) * WALL_HEIGHT;
}

export function damagePiece(hp: number, damage: number): number {
  return Math.max(0, hp - damage);
}
