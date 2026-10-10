// Buildable base pieces. Pure.
import type { Cost } from './items';

export const GRID = 2;

export const PIECES = {
  floor: { name: 'Floor Plate', cost: { regolith: 2 } as Cost },
  wall: { name: 'Hull Wall', cost: { regolith: 3, biomass: 1 } as Cost },
  generator: { name: 'O2 Generator', cost: { ferrite: 4, biomass: 6 } as Cost },
  fabricator: { name: 'Fabricator', cost: { regolith: 6, biomass: 4 } as Cost },
} as const;

export type PieceKind = keyof typeof PIECES;
export const PIECE_ORDER: PieceKind[] = ['floor', 'wall', 'generator', 'fabricator'];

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

/**
 * Snap a world point to the build grid. Walls sit on cell edges so they line up
 * with floor plate borders; everything else sits on cell centres.
 */
export function snapPiece(kind: PieceKind, x: number, z: number, rot: number): PlacedPiece {
  const r = ((rot % 4) + 4) % 4;
  if (kind !== 'wall') {
    return { kind, x: (Math.floor(x / GRID) + 0.5) * GRID, z: (Math.floor(z / GRID) + 0.5) * GRID, rot: r };
  }
  // Wall along X (rot 0/2) lies on a horizontal edge: centre x, edge z.
  if (r % 2 === 0) return { kind, x: (Math.floor(x / GRID) + 0.5) * GRID, z: Math.round(z / GRID) * GRID, rot: r };
  return { kind, x: Math.round(x / GRID) * GRID, z: (Math.floor(z / GRID) + 0.5) * GRID, rot: r };
}

export function samePlacement(a: PlacedPiece, b: PlacedPiece): boolean {
  return a.kind === b.kind && a.x === b.x && a.z === b.z && a.rot % 2 === b.rot % 2;
}

/** Axis-aligned half extents used for collision (floors are walkable, so none). */
export function pieceHalfExtents(p: PlacedPiece): { hx: number; hz: number } | null {
  switch (p.kind) {
    case 'floor':
      return null;
    case 'wall':
      return p.rot % 2 === 0 ? { hx: GRID / 2, hz: 0.15 } : { hx: 0.15, hz: GRID / 2 };
    case 'generator':
    case 'fabricator':
      return { hx: 0.6, hz: 0.6 };
  }
}
