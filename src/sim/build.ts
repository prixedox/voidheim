// Buildable base pieces: catalogue, grid snapping, footprints, structural support, comfort. Pure.
import type { Cost } from './items';

export const GRID = 2;
export const WALL_HEIGHT = 2.6;
/** Roof panels rise this much across one cell. */
export const ROOF_RISE = 1.2;

export type PieceCategory = 'structure' | 'crafting' | 'furniture' | 'utility';
/** Structural material: how much support survives each step away from the ground. */
export type Material = 'composite' | 'timber' | 'device';

export interface PieceDef {
  name: string;
  category: PieceCategory;
  cost: Cost;
  maxHp: number;
  material: Material;
  /** Comfort category it provides (one point per distinct category nearby). */
  comfort?: 'heat' | 'rest' | 'light' | 'table' | 'banner';
  description: string;
}

const p = (name: string, category: PieceCategory, cost: Cost, maxHp: number, material: Material, description: string, extra: Partial<PieceDef> = {}): PieceDef => ({
  name, category, cost, maxHp, material, description, ...extra,
});

export const PIECES = {
  floor: p('Floor Plate', 'structure', { regolith: 2 }, 100, 'composite', 'Walkable plate. Stacks on walls for upper storeys.'),
  wall: p('Hull Wall', 'structure', { regolith: 3, biomass: 1 }, 200, 'composite', 'Full-height wall.'),
  half_wall: p('Half Wall', 'structure', { regolith: 2 }, 120, 'composite', 'Waist-high wall.'),
  window_wall: p('Window Wall', 'structure', { regolith: 3, chitin: 1 }, 160, 'composite', 'Wall with a viewport.'),
  door: p('Hatch Door', 'structure', { regolith: 2, flint: 1 }, 150, 'composite', 'Opens with E.'),
  ramp: p('Ramp', 'structure', { regolith: 4 }, 120, 'composite', 'Climbs one storey.'),
  roof: p('Roof Panel', 'structure', { regolith: 2, biomass: 2 }, 100, 'composite', 'Sloped cover. Counts as shelter.'),
  pillar: p('Sporewood Pillar', 'structure', { sporewood: 2 }, 150, 'timber', 'Carries load much further than composite.'),
  spike_wall: p('Spike Barricade', 'structure', { regolith: 2, flint: 4 }, 250, 'composite', 'Creatures that chew it get hurt.'),
  generator: p('O2 Generator', 'utility', { regolith: 6, chitin: 4, biomass: 6 }, 150, 'device', '12 m breathable bubble. Raids target it.'),
  fabricator: p('Fabricator', 'crafting', { regolith: 6, biomass: 4 }, 150, 'device', 'Crafting station. Extensions within 6 m raise its level.'),
  tool_rack: p('Tool Rack', 'crafting', { biomass: 6, flint: 4 }, 100, 'device', 'Fabricator extension: +1 level.'),
  power_coupler: p('Power Coupler', 'crafting', { duralloy: 4, regolith: 4 }, 120, 'device', 'Fabricator extension: +1 level.'),
  precision_lathe: p('Precision Lathe', 'crafting', { ironite: 4, sporewood: 4 }, 150, 'device', 'Fabricator extension: +1 level.'),
  smelter: p('Smelter', 'crafting', { regolith: 12, resin: 3 }, 200, 'device', 'Ore + sporewood → ingots, over time.'),
  stove: p('Stove', 'crafting', { regolith: 4, biomass: 2 }, 120, 'device', 'Cooks raw meat and simple meals.'),
  cooking_pot: p('Cooking Pot', 'crafting', { regolith: 4, ferrite_bar: 2, resin: 2 }, 100, 'device', 'Stove extension: hearty meals and brew bases.'),
  fermenter: p('Fermenter', 'crafting', { sporewood: 8, resin: 4, ferrite_bar: 2 }, 150, 'device', 'Brew bases ferment into tonics, 90 s each.'),
  kiln: p('Kiln', 'crafting', { regolith: 10, flint: 6 }, 150, 'device', 'Chars sporewood into carbon.'),
  blast_furnace: p('Blast Furnace', 'crafting', { ironite: 8, obsidian: 6, regolith: 10 }, 250, 'device', 'Burns carbon hot enough to melt argentite ore.'),
  forge: p('Crystal Forge', 'crafting', { crystal: 6, argentite: 4, wyrm_scale: 1 }, 250, 'device', 'Works void crystal.'),
  chest: p('Storage Crate', 'furniture', { regolith: 4, biomass: 2 }, 100, 'device', 'Stores up to 16 kinds of item.'),
  bed: p('Bunk', 'furniture', { hide: 3, biomass: 6 }, 100, 'device', 'Sleep through the night; sets your respawn point.', { comfort: 'rest' }),
  heater: p('Heater', 'furniture', { regolith: 4, flint: 2 }, 120, 'device', 'Burns biomass. Warmth and light: needed to rest.', { comfort: 'heat' }),
  lamp: p('Glow Lamp', 'furniture', { regolith: 2, glowberry: 5 }, 60, 'device', 'Light. +1 comfort.', { comfort: 'light' }),
  table: p('Table', 'furniture', { regolith: 4, biomass: 2 }, 80, 'device', '+1 comfort.', { comfort: 'table' }),
  banner: p('Banner', 'furniture', { hide: 2, biomass: 2 }, 60, 'device', '+1 comfort.', { comfort: 'banner' }),
  portal: p('Portal', 'utility', { sporewood: 10, resin: 6, ancient_spore: 2 }, 200, 'device', 'Links to the portal with the same tag. Ores and bars can\'t pass.'),
  grow_plot: p('Grow Plot', 'utility', { regolith: 2, biomass: 4 }, 80, 'device', 'Plant spore seeds or tubers.'),
  sled: p('Hover Sled', 'utility', { ironite: 6, sporewood: 8, ooze: 4 }, 300, 'device', 'Rideable. Fast, and floats over acid.'),
} as const satisfies Record<string, PieceDef>;

export type PieceKind = keyof typeof PIECES;
export const PIECE_DEFS: Record<PieceKind, PieceDef> = PIECES;
export const PIECE_KINDS = Object.keys(PIECES) as PieceKind[];
export const CATEGORY_ORDER: PieceCategory[] = ['structure', 'crafting', 'furniture', 'utility'];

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
/** Crafting requires standing this close to a station (or the crash pod's fabricator). */
export const CRAFT_RADIUS = 6;
/** Extensions count for fabricators within this distance. */
export const EXTENSION_RADIUS = 6;
export const COMFORT_RADIUS = 10;

const EDGE_KINDS: PieceKind[] = ['wall', 'half_wall', 'window_wall', 'door', 'spike_wall'];
export const onEdge = (k: PieceKind) => EDGE_KINDS.includes(k);
const CELL_KINDS: PieceKind[] = ['floor', 'ramp', 'roof'];
/** Walkable surfaces: you stand on them rather than bump into them. */
export const isSurface = (k: PieceKind) => CELL_KINDS.includes(k);

/**
 * Snap a world point to the build grid. Walls sit on cell edges so they line up with floor borders;
 * floors, ramps and roofs fill cells; everything else sits on cell centres.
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

function slot(k: PieceKind): string {
  if (onEdge(k)) return 'edge';
  if (k === 'floor' || k === 'ramp') return 'cell';
  if (k === 'roof') return 'roof';
  if (k === 'pillar') return 'pillar';
  return 'machine';
}

export function samePlacement(a: PlacedPiece, b: PlacedPiece): boolean {
  return slot(a.kind) === slot(b.kind) && a.x === b.x && a.z === b.z && (!onEdge(a.kind) || a.rot % 2 === b.rot % 2);
}

/** Height of a piece's solid body. */
export function pieceHeight(k: PieceKind): number {
  switch (k) {
    case 'floor': return 0.2;
    case 'half_wall': return 1.3;
    case 'ramp': return WALL_HEIGHT;
    case 'roof': return ROOF_RISE;
    case 'pillar': case 'wall': case 'window_wall': case 'door': case 'spike_wall': return WALL_HEIGHT;
    case 'bed': case 'table': case 'chest': case 'grow_plot': case 'sled': return 0.9;
    default: return 1.8;
  }
}

/**
 * Axis-aligned half extents (x, z) of the footprint. `solid` says whether bodies collide with it
 * (walkable surfaces and the sled do not). Doors report their closed extents; callers skip open doors.
 */
export function pieceFootprint(pc: PlacedPiece): { hx: number; hz: number; solid: boolean } {
  const k = pc.kind;
  if (onEdge(k)) return pc.rot % 2 === 0 ? { hx: GRID / 2, hz: 0.15, solid: true } : { hx: 0.15, hz: GRID / 2, solid: true };
  if (isSurface(k)) return { hx: GRID / 2, hz: GRID / 2, solid: false };
  if (k === 'pillar') return { hx: 0.2, hz: 0.2, solid: true };
  if (k === 'grow_plot') return { hx: 0.9, hz: 0.9, solid: false };
  if (k === 'sled') return { hx: 0.9, hz: 0.9, solid: false };
  if (k === 'bed') return pc.rot % 2 === 0 ? { hx: 0.6, hz: 1.0, solid: true } : { hx: 1.0, hz: 0.6, solid: true };
  if (k === 'portal') return pc.rot % 2 === 0 ? { hx: 1.0, hz: 0.3, solid: true } : { hx: 0.3, hz: 1.0, solid: true };
  if (k === 'lamp' || k === 'banner') return { hx: 0.25, hz: 0.25, solid: true };
  return { hx: 0.6, hz: 0.6, solid: true };
}

/** v2 API: collision half extents, or null for walkable pieces. */
export function pieceHalfExtents(pc: PlacedPiece): { hx: number; hz: number } | null {
  const f = pieceFootprint(pc);
  return f.solid ? { hx: f.hx, hz: f.hz } : null;
}

/** True if wall/door `edge` lies on one of the four borders of the cell centred at (cx, cz). */
export function bordersCell(edge: PlacedPiece, cx: number, cz: number): boolean {
  if (!onEdge(edge.kind)) return false;
  const h = GRID / 2;
  if (edge.rot % 2 === 0) return edge.x === cx && Math.abs(Math.abs(edge.z - cz) - h) < 1e-9;
  return edge.z === cz && Math.abs(Math.abs(edge.x - cx) - h) < 1e-9;
}

/**
 * Walking height on a slope (ramp or roof) whose low edge sits at `baseY`, or null outside its footprint.
 * It climbs toward direction (sin(rot·90°), cos(rot·90°)).
 */
export function slopeHeightAt(piece: PlacedPiece, baseY: number, x: number, z: number): number | null {
  const h = GRID / 2;
  if (Math.abs(x - piece.x) > h || Math.abs(z - piece.z) > h) return null;
  const a = (piece.rot * Math.PI) / 2;
  const along = (x - piece.x) * Math.round(Math.sin(a)) + (z - piece.z) * Math.round(Math.cos(a));
  const rise = piece.kind === 'roof' ? ROOF_RISE : WALL_HEIGHT;
  return baseY + ((along + h) / GRID) * rise;
}

export function damagePiece(hp: number, damage: number): number {
  return Math.max(0, hp - damage);
}

// ---------- structural integrity ----------

/** Fraction of support kept per step: [vertical (resting on what's below), horizontal (hanging off a side)]. */
const SUPPORT_KEEP: Record<Material, [number, number]> = {
  composite: [0.95, 0.7],
  timber: [1, 0.85],
  device: [0.9, 0.5],
};
/** Below this a piece can't stand. */
export const MIN_SUPPORT = 0.2;

export interface SupportNode {
  piece: PlacedPiece;
  /** Build height (bottom of the piece). */
  y: number;
  /** Resting on terrain. */
  grounded: boolean;
}

interface Box {
  x0: number; x1: number; y0: number; y1: number; z0: number; z1: number;
}

function box(n: SupportNode): Box {
  const f = pieceFootprint(n.piece);
  return { x0: n.piece.x - f.hx, x1: n.piece.x + f.hx, y0: n.y, y1: n.y + pieceHeight(n.piece.kind), z0: n.piece.z - f.hz, z1: n.piece.z + f.hz };
}

const TOUCH = 0.06;
function touching(a: Box, b: Box): boolean {
  return a.x0 <= b.x1 + TOUCH && b.x0 <= a.x1 + TOUCH && a.y0 <= b.y1 + TOUCH && b.y0 <= a.y1 + TOUCH && a.z0 <= b.z1 + TOUCH && b.z0 <= a.z1 + TOUCH;
}

/**
 * Support of every node, 0..1. Grounded pieces get 1; support flows to touching pieces, keeping the
 * vertical share when the receiver sits on top of the giver and the horizontal share otherwise.
 */
export function computeSupport(nodes: SupportNode[]): number[] {
  const boxes = nodes.map(box);
  const support = nodes.map((n): number => (n.grounded ? 1 : 0));
  const neighbours = nodes.map((_, i) => nodes.map((__, j) => j).filter((j) => j !== i && touching(boxes[i], boxes[j])));
  // Dijkstra-style relaxation from the strongest node outward.
  const done = new Array(nodes.length).fill(false);
  for (;;) {
    let best = -1;
    for (let i = 0; i < nodes.length; i++) if (!done[i] && support[i] > 0 && (best < 0 || support[i] > support[best])) best = i;
    if (best < 0) break;
    done[best] = true;
    for (const j of neighbours[best]) {
      if (done[j] || nodes[j].grounded) continue;
      // Thin pieces side by side (floor next to floor) touch top-to-top: that is hanging, not resting.
      const restsOn = boxes[j].y0 >= boxes[best].y1 - 0.3 && boxes[j].y0 > boxes[best].y0 + 0.1;
      const [vertical, horizontal] = SUPPORT_KEEP[nodes[j].piece.kind === 'pillar' || nodes[best].piece.kind === 'pillar' ? 'timber' : PIECES[nodes[j].piece.kind].material];
      const s = support[best] * (restsOn ? vertical : horizontal);
      if (s > support[j]) support[j] = s;
    }
  }
  return support;
}

// ---------- comfort ----------

/** 1 + one point per distinct comfort category within COMFORT_RADIUS. */
export function comfortLevel(pieces: PlacedPiece[], x: number, z: number): number {
  const kinds = new Set<string>();
  for (const pc of pieces) {
    const c = PIECE_DEFS[pc.kind].comfort;
    if (c && Math.hypot(pc.x - x, pc.z - z) <= COMFORT_RADIUS) kinds.add(c);
  }
  return 1 + kinds.size;
}
