// Sealed habitats: rooms found by flood fill over the build grid. A room is sealed when every cell has a
// floor plate and a ceiling, and every side is closed by a wall, window, shut door or airlock. Pure.
import { GRID, isRoof, shapeOf, WALL_HEIGHT, type PieceKind, type PlacedPiece } from './build';

/** Larger enclosures don't hold pressure; the flood stops here. */
export const MAX_ROOM_CELLS = 64;
/** An edge piece belongs to a floor's level when its bottom is this close to the floor's top. */
const LEVEL_TOLERANCE = 0.6;
const FLOOR_TOP = 0.2;

export interface HabPiece {
  piece: PlacedPiece;
  /** Build height (bottom of the piece). */
  y: number;
  /** Doors stand open. */
  open: boolean;
}

export interface Room {
  /** Cell centres. */
  cells: { x: number; z: number }[];
  /** Build height of its floor plates. */
  y: number;
  sealed: boolean;
  /** Why it isn't sealed, for the player. */
  leak: string | null;
}

/** Airlocks cycle: they keep a room sealed even while you pass through. */
export const sealsWhileOpen = (k: PieceKind) => k === 'airlock';

function seals(h: HabPiece): boolean {
  const shape = shapeOf(h.piece.kind);
  if (shape === 'wall' || shape === 'window') return true;
  if (shape === 'door') return !h.open || sealsWhileOpen(h.piece.kind);
  return false;
}

const key = (x: number, z: number) => `${x},${z}`;

/** Every room the floors form. Each floor plate belongs to exactly one room. */
export function findRooms(pieces: HabPiece[]): Room[] {
  const floors = pieces.filter((h) => shapeOf(h.piece.kind) === 'floor');
  const edges = pieces.filter((h) => ['wall', 'window', 'door', 'half_wall', 'spikes'].includes(shapeOf(h.piece.kind)));
  const ceilings = pieces.filter((h) => shapeOf(h.piece.kind) === 'floor' || isRoof(h.piece.kind));

  const floorAt = (x: number, z: number, y: number) => floors.find((f) => f.piece.x === x && f.piece.z === z && Math.abs(f.y - y) < 0.3);
  /** Edge pieces between cell (x, z) and its neighbour one step (dx, dz) away, at level y. */
  const edgeAt = (x: number, z: number, dx: number, dz: number, y: number) => {
    const ex = x + (dx * GRID) / 2;
    const ez = z + (dz * GRID) / 2;
    // Edges along x (rot 0/2) close a step in z, and the other way round.
    const along = dz !== 0 ? 0 : 1;
    return edges.filter((e) => e.piece.x === ex && e.piece.z === ez && e.piece.rot % 2 === along && Math.abs(e.y - (y + FLOOR_TOP)) < LEVEL_TOLERANCE);
  };
  const roofed = (x: number, z: number, y: number) =>
    ceilings.some((c) => c.piece.x === x && c.piece.z === z && c.y > y + 1.6 && c.y < y + WALL_HEIGHT * 1.6);

  const seen = new Set<HabPiece>();
  const rooms: Room[] = [];
  for (const start of floors) {
    if (seen.has(start)) continue;
    const y = start.y;
    const cells: { x: number; z: number }[] = [];
    const visited = new Set<string>([key(start.piece.x, start.piece.z)]);
    const queue = [start];
    seen.add(start);
    let leak: string | null = null;
    while (queue.length) {
      const f = queue.shift() as HabPiece;
      const { x, z } = f.piece;
      cells.push({ x, z });
      if (!roofed(x, z, y)) leak ??= 'No roof over part of the floor.';
      for (const [dx, dz] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        const side = edgeAt(x, z, dx, dz, y);
        if (side.some(seals)) continue;
        const nx = x + dx * GRID;
        const nz = z + dz * GRID;
        const next = floorAt(nx, nz, y);
        if (!next) {
          leak ??= side.some((e) => shapeOf(e.piece.kind) === 'door') ? 'A door stands open (an airlock would keep the air in).' : 'A side is open to the outside.';
          continue;
        }
        if (visited.has(key(nx, nz))) continue;
        visited.add(key(nx, nz));
        seen.add(next);
        queue.push(next);
      }
      if (cells.length + queue.length > MAX_ROOM_CELLS) {
        leak ??= `Too big to hold pressure (over ${MAX_ROOM_CELLS} floor plates).`;
        // Claim the rest of the connected floor without inspecting it further.
        for (const q of queue.splice(0)) cells.push({ x: q.piece.x, z: q.piece.z });
      }
    }
    rooms.push({ cells, y, sealed: leak === null, leak });
  }
  return rooms;
}

/** The room whose floor is under (x, z) at feet height `feetY`, if any. */
export function roomAt(rooms: Room[], x: number, z: number, feetY: number): Room | null {
  return rooms.find((r) => Math.abs(feetY - (r.y + FLOOR_TOP)) < 0.5 && r.cells.some((c) => Math.abs(x - c.x) <= GRID / 2 && Math.abs(z - c.z) <= GRID / 2)) ?? null;
}

/** Pieces standing inside a room: on one of its cells, between its floor and its ceiling. */
export function inRoom(room: Room, piece: PlacedPiece, y: number): boolean {
  if (Math.abs(y - (room.y + FLOOR_TOP)) > 0.5) return false;
  return room.cells.some((c) => Math.abs(piece.x - c.x) < GRID / 2 && Math.abs(piece.z - c.z) < GRID / 2);
}

