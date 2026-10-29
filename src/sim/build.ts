// Buildable base pieces: catalogue, grid snapping, footprints, structural support, comfort. Pure.
import type { Cost } from './items';
import { PRIORITY, type PowerSpec } from './power';

export const GRID = 2;
export const WALL_HEIGHT = 2.6;
/** Roof panels rise this much across one cell; steep ones this much. */
export const ROOF_RISE = 1.2;
export const ROOF_STEEP_RISE = 2;
/** Beams are a bar this thick at the top of a wall's height. */
export const BEAM_THICKNESS = 0.3;

export type PieceCategory = 'composite' | 'timber' | 'ironite' | 'glass' | 'crafting' | 'furniture' | 'utility' | 'defence';
/** Structural material: how much support survives each step away from the ground. */
export type Material = 'composite' | 'timber' | 'ironite' | 'glass' | 'device';
/** Structural shapes share placement, footprint and support rules whatever they are made of. */
export type Shape = 'floor' | 'wall' | 'half_wall' | 'window' | 'door' | 'ramp' | 'roof' | 'roof_steep' | 'gable' | 'beam' | 'pillar' | 'spikes' | 'object';
export type Comfort = 'heat' | 'rest' | 'light' | 'table' | 'banner' | 'seat' | 'rug' | 'display';

export interface PieceDef {
  name: string;
  category: PieceCategory;
  shape: Shape;
  cost: Cost;
  maxHp: number;
  material: Material;
  /** Comfort category it provides (one point per distinct category in the room). */
  comfort?: Comfort;
  /** How it takes part in a power network. */
  power?: PowerSpec;
  description: string;
}

/** A non-structural piece: stations, furniture, utilities. */
const p = (name: string, category: PieceCategory, cost: Cost, maxHp: number, material: Material, description: string, extra: Partial<PieceDef> = {}): PieceDef => ({
  name, category, shape: 'object', cost, maxHp, material, description, ...extra,
});

/** A structural piece: its shape decides how it snaps and stands; its material, how far it carries load. */
const st = (shape: Shape, material: Exclude<Material, 'device'>, name: string, cost: Cost, maxHp: number, description: string): PieceDef => ({
  name, category: material === 'composite' ? 'composite' : material, shape, cost, maxHp, material, description,
});

export const PIECES = {
  // Composite: regolith panels. Cheap, heavy, weak spans.
  floor: st('floor', 'composite', 'Floor Plate', { regolith: 2 }, 100, 'Walkable plate. Stacks on walls for upper storeys.'),
  wall: st('wall', 'composite', 'Hull Wall', { regolith: 3, biomass: 1 }, 200, 'Full-height wall.'),
  half_wall: st('half_wall', 'composite', 'Half Wall', { regolith: 2 }, 120, 'Waist-high wall.'),
  window_wall: st('window', 'composite', 'Window Wall', { regolith: 3, chitin: 1 }, 160, 'Wall with a viewport.'),
  door: st('door', 'composite', 'Hatch Door', { regolith: 2, flint: 1 }, 150, 'Opens with E.'),
  ramp: st('ramp', 'composite', 'Ramp', { regolith: 4 }, 120, 'Climbs one storey.'),
  roof: st('roof', 'composite', 'Roof Panel', { regolith: 2, biomass: 2 }, 100, 'Shallow sloped cover. Counts as shelter.'),
  roof_steep: st('roof_steep', 'composite', 'Steep Roof Panel', { regolith: 3, biomass: 2 }, 100, 'Steep cover: climbs a full metre more per cell.'),
  gable: st('gable', 'composite', 'Gable Panel', { regolith: 1 }, 80, 'Closes a roof end: stands on a wall, rising the way it faces (R turns it).'),
  beam: st('beam', 'composite', 'Composite Beam', { regolith: 2 }, 100, 'Spans a cell edge at wall height; floors rest on it.'),
  // Timber: sporewood. Light, carries load far.
  pillar: st('pillar', 'timber', 'Sporewood Pole', { sporewood: 2 }, 150, 'Carries load much further than composite.'),
  timber_floor: st('floor', 'timber', 'Sporewood Floor', { sporewood: 2 }, 100, 'Plank floor.'),
  timber_wall: st('wall', 'timber', 'Sporewood Wall', { sporewood: 3 }, 150, 'Plank wall.'),
  timber_half_wall: st('half_wall', 'timber', 'Sporewood Railing', { sporewood: 2 }, 100, 'Waist-high plank wall.'),
  timber_window: st('window', 'timber', 'Sporewood Window Wall', { sporewood: 3, resin: 1 }, 120, 'Plank wall with an opening.'),
  timber_door: st('door', 'timber', 'Sporewood Door', { sporewood: 4, resin: 1 }, 120, 'Opens with E.'),
  timber_stairs: st('ramp', 'timber', 'Sporewood Stairs', { sporewood: 4 }, 100, 'Climbs one storey.'),
  timber_roof: st('roof', 'timber', 'Shingle Roof', { sporewood: 2, resin: 1 }, 90, 'Shallow cover.'),
  timber_roof_steep: st('roof_steep', 'timber', 'Steep Shingle Roof', { sporewood: 3, resin: 1 }, 90, 'Steep cover.'),
  timber_gable: st('gable', 'timber', 'Plank Gable', { sporewood: 1 }, 70, 'Closes a roof end above a wall.'),
  timber_beam: st('beam', 'timber', 'Sporewood Beam', { sporewood: 2 }, 120, 'Spans a cell edge at wall height; floors rest on it.'),
  // Ironite: reinforced. Strong and stiff; the material of keeps.
  ironite_floor: st('floor', 'ironite', 'Ironite Deck', { ironite: 1, regolith: 2 }, 300, 'Reinforced floor.'),
  ironite_wall: st('wall', 'ironite', 'Ironite Wall', { ironite: 2, regolith: 3 }, 500, 'Reinforced wall: shrugs off raids.'),
  ironite_half_wall: st('half_wall', 'ironite', 'Ironite Parapet', { ironite: 1, regolith: 2 }, 300, 'Reinforced waist-high wall.'),
  ironite_gate: st('door', 'ironite', 'Ironite Gate', { ironite: 3, regolith: 2 }, 450, 'Heavy gate. Opens with E.'),
  airlock: st('door', 'composite', 'Airlock', { regolith: 6, chitin: 4, flint: 2 }, 200, 'A door that cycles: walk through without venting the room.'),
  ironite_beam: st('beam', 'ironite', 'Ironite Girder', { ironite: 1 }, 300, 'Stiff span at wall height.'),
  ironite_pole: st('pillar', 'ironite', 'Ironite Column', { ironite: 2 }, 400, 'The strongest support.'),
  ironite_roof: st('roof', 'ironite', 'Ironite Roof', { ironite: 1, regolith: 2 }, 250, 'Reinforced cover.'),
  ironite_gable: st('gable', 'ironite', 'Ironite Gable', { ironite: 1 }, 200, 'Closes a roof end above a wall.'),
  // Crystal glass: see-through, fragile, short spans.
  glass_wall: st('window', 'glass', 'Crystal Pane', { crystal: 2, argentite: 1 }, 100, 'A full wall of crystal glass.'),
  glass_roof: st('roof', 'glass', 'Crystal Skylight', { crystal: 2, argentite: 1 }, 80, 'Glass roof: shelter that lets the light in.'),
  glass_floor: st('floor', 'glass', 'Crystal Floor', { crystal: 2, argentite: 1 }, 80, 'Walk on light.'),
  // Defence
  spike_wall: { ...st('spikes', 'composite', 'Spike Barricade', { regolith: 2, flint: 4 }, 250, 'Creatures that chew it get hurt.'), category: 'defence' },
  timber_stakes: { ...st('spikes', 'timber', 'Stake Wall', { sporewood: 4 }, 300, 'Sharpened trunks: creatures that chew it get hurt.'), category: 'defence' },
  turret: p('Bolt Turret', 'defence', { ironite: 4, ferrite_bar: 4, regolith: 6 }, 250, 'device', 'Shoots bolts from its magazine at creatures within 25 m. Draws 1 kW.', { power: { role: 'consumer', demand: 1, priority: PRIORITY.defence } }),
  generator: p('O2 Generator', 'utility', { regolith: 6, chitin: 4, biomass: 6 }, 150, 'device', 'Draws 2 kW. Pressurises the sealed room it stands in; outdoors, an 8 m bubble. Raids target it.', { power: { role: 'consumer', demand: 2, priority: PRIORITY.lifeSupport } }),
  solar_panel: p('Solar Panel', 'utility', { regolith: 4, flint: 4, chitin: 2 }, 100, 'device', 'Up to 4 kW in full sun, nothing at night.', { power: { role: 'source', output: 4 } }),
  biomass_burner: p('Biomass Burner', 'utility', { regolith: 6, flint: 2 }, 150, 'device', '5 kW while it burns biomass (one per 45 s), day or night.', { power: { role: 'source', output: 5 } }),
  battery: p('Battery Bank', 'utility', { regolith: 6, chitin: 4, resin: 1 }, 120, 'device', 'Stores 1200 kJ: five minutes of a 4 kW load.', { power: { role: 'battery', capacity: 1200 } }),
  reclaimer: p('Reclaimer', 'utility', { regolith: 12, chitin: 6, biomass: 8, flint: 4 }, 200, 'device', 'Reclaims the ground around it, a little more each day up to 60 m, while it has power and shares a network with a pressurised habitat. Nothing wild spawns on held ground. Draws 3 kW, it is loud, and swarms come for it.', { power: { role: 'consumer', demand: 3, priority: PRIORITY.comfort } }),
  shield_emitter: p('Radiation Shield', 'utility', { regolith: 6, flint: 4, chitin: 4 }, 120, 'device', 'Shields the pressurised room it stands in from solar flares. Draws 1 kW.', { power: { role: 'consumer', demand: 1, priority: PRIORITY.lifeSupport } }),
  drill: p('Ore Drill', 'crafting', { duralloy: 6, ferrite_bar: 4, regolith: 8 }, 200, 'device', 'Build it on a boulder or a vein up to tier 2: it fills its hopper with one ore every 30 s. Draws 3 kW, and it is loud.', { power: { role: 'consumer', demand: 3, priority: PRIORITY.industry } }),
  hauler: p('Hauler Drone Pad', 'utility', { ironite: 4, duralloy: 4, chitin: 6 }, 150, 'device', 'Its drone empties drills, machines and fabricator queues into crates, and feeds machines from crates, within 60 m. Draws 1 kW.', { power: { role: 'consumer', demand: 1, priority: PRIORITY.industry } }),
  pylon: p('Power Pylon', 'utility', { regolith: 2, flint: 2, chitin: 1 }, 80, 'device', 'Links everything within 15 m into one power network.', { power: { role: 'pylon' } }),
  fabricator: p('Fabricator', 'crafting', { regolith: 6, biomass: 4 }, 150, 'device', 'Crafting station. Extensions within 6 m raise its level.'),
  lab: p('Survey Lab', 'crafting', { regolith: 8, chitin: 6, flint: 4 }, 150, 'device', 'Research tech with survey data, and analyse specimens for more. Draws 1 kW.', { power: { role: 'consumer', demand: 1, priority: PRIORITY.industry } }),
  tool_rack: p('Tool Rack', 'crafting', { biomass: 6, flint: 4 }, 100, 'device', 'Fabricator extension: +1 level.'),
  power_coupler: p('Power Coupler', 'crafting', { duralloy: 4, regolith: 4 }, 120, 'device', 'Fabricator extension: +1 level.'),
  precision_lathe: p('Precision Lathe', 'crafting', { ironite: 4, sporewood: 4 }, 150, 'device', 'Fabricator extension: +1 level.'),
  smelter: p('Smelter', 'crafting', { regolith: 12, resin: 3 }, 200, 'device', 'Ore → ingots over time. Draws 3 kW while working.', { power: { role: 'consumer', demand: 3, priority: PRIORITY.industry } }),
  stove: p('Stove', 'crafting', { regolith: 4, biomass: 2 }, 120, 'device', 'Cooks raw meat and simple meals.'),
  cooking_pot: p('Cooking Pot', 'crafting', { regolith: 4, ferrite_bar: 2, resin: 2 }, 100, 'device', 'Stove extension: hearty meals.'),
  kiln: p('Kiln', 'crafting', { regolith: 10, flint: 6 }, 150, 'device', 'Chars sporewood into carbon. Draws 2 kW while working.', { power: { role: 'consumer', demand: 2, priority: PRIORITY.industry } }),
  blast_furnace: p('Blast Furnace', 'crafting', { ironite: 8, obsidian: 6, regolith: 10 }, 250, 'device', 'Melts argentite ore with carbon flux. Draws 5 kW while working.', { power: { role: 'consumer', demand: 5, priority: PRIORITY.industry } }),
  forge: p('Crystal Forge', 'crafting', { crystal: 6, argentite: 4, wyrm_scale: 1 }, 250, 'device', 'Works void crystal. Extensions within 6 m raise its level.'),
  void_anvil: p('Void Anvil', 'crafting', { argentite: 4, obsidian: 6 }, 200, 'device', 'Forge extension: +1 level.'),
  crystal_lens: p('Crystal Lens', 'crafting', { crystal: 6, argentite: 2 }, 150, 'device', 'Forge extension: +1 level.'),
  chest: p('Storage Crate', 'furniture', { regolith: 4, biomass: 2 }, 100, 'device', 'Stores up to 16 kinds of item.'),
  bed: p('Bunk', 'furniture', { hide: 3, biomass: 6 }, 100, 'device', 'Sleep through the night; sets your respawn point.', { comfort: 'rest' }),
  heater: p('Electric Heater', 'furniture', { regolith: 4, flint: 2 }, 120, 'device', 'Warmth within 8 m while powered. Draws 2 kW. Comfort.', { comfort: 'heat', power: { role: 'consumer', demand: 2, priority: PRIORITY.comfort } }),
  lamp: p('Glow Lamp', 'furniture', { regolith: 2, glowberry: 5 }, 60, 'device', 'Light while powered. Draws 0.3 kW. Comfort.', { comfort: 'light', power: { role: 'consumer', demand: 0.3, priority: PRIORITY.comfort } }),
  table: p('Table', 'furniture', { regolith: 4, biomass: 2 }, 80, 'device', '+1 comfort.', { comfort: 'table' }),
  banner: p('Banner', 'furniture', { hide: 2, biomass: 2 }, 60, 'device', '+1 comfort.', { comfort: 'banner' }),
  banner_forest: p('Spore Banner', 'furniture', { hide: 2, resin: 2 }, 60, 'device', 'Banner of the Spore Forest. Banner comfort.', { comfort: 'banner' }),
  banner_frost: p('Pelt Banner', 'furniture', { frost_pelt: 2, hide: 1 }, 60, 'device', 'Banner of the Frost Peaks. Banner comfort.', { comfort: 'banner' }),
  chair: p('Sporewood Chair', 'furniture', { sporewood: 3 }, 60, 'device', '+1 comfort.', { comfort: 'seat' }),
  rug: p('Hide Rug', 'furniture', { hide: 4 }, 40, 'device', '+1 comfort.', { comfort: 'rug' }),
  shelf: p('Shelf', 'furniture', { sporewood: 4 }, 60, 'device', 'Somewhere to put things.'),
  trophy_stand: p('Specimen Stand', 'furniture', { sporewood: 2, resin: 1 }, 60, 'device', 'Shows off a kill. +1 comfort.', { comfort: 'display' }),
  armor_stand: p('Armour Stand', 'furniture', { sporewood: 3, ferrite_bar: 1 }, 80, 'device', 'Display stand. Display comfort.', { comfort: 'display' }),
  portal: p('Teleport Pad', 'utility', { sporewood: 10, resin: 6, ancient_spore: 2 }, 200, 'device', 'Links to the teleport pad with the same tag. Each jump draws stored power by load: 60 kJ per 25 kg.', { power: { role: 'consumer', demand: 0.1, priority: PRIORITY.comfort } }),
  grow_plot: p('Grow Plot', 'utility', { regolith: 2, biomass: 4 }, 80, 'device', 'Plant spore seeds or tubers.'),
  sled: p('Rover', 'utility', { duralloy: 6, ferrite_bar: 4, regolith: 10, chitin: 4 }, 300, 'device', 'Drive it (E): fast, hovers over acid, headlights at night. Shift+E opens its 4-kind cargo hold.'),
  landing_beacon: p('Landing Beacon', 'utility', { regolith: 4, ironite: 2, glowberry: 3 }, 100, 'device', 'Tag it (E) and the repaired shuttle can land here. E again calls the shuttle home.'),
} as const satisfies Record<string, PieceDef>;

export type PieceKind = keyof typeof PIECES;
export const PIECE_DEFS: Record<PieceKind, PieceDef> = PIECES;
export const PIECE_KINDS = Object.keys(PIECES) as PieceKind[];
export const CATEGORY_ORDER: PieceCategory[] = ['composite', 'timber', 'ironite', 'glass', 'crafting', 'furniture', 'utility', 'defence'];

export interface PlacedPiece {
  kind: PieceKind;
  x: number;
  z: number;
  /** Quarter turns, 0..3. */
  rot: number;
}

/** Breathable radius around an O2 generator (the crash pod uses POD_O2_RADIUS). */
export const GENERATOR_RADIUS = 8;
export const POD_O2_RADIUS = 14;
/** Crafting requires standing this close to a station (or the crash pod's fabricator). */
export const CRAFT_RADIUS = 6;
/** Extensions count for fabricators within this distance. */
export const EXTENSION_RADIUS = 6;

export const shapeOf = (k: PieceKind): Shape => PIECE_DEFS[k].shape;
const EDGE_SHAPES: Shape[] = ['wall', 'half_wall', 'window', 'door', 'spikes', 'beam', 'gable'];
export const onEdge = (k: PieceKind) => EDGE_SHAPES.includes(shapeOf(k));
const SURFACE_SHAPES: Shape[] = ['floor', 'ramp', 'roof', 'roof_steep'];
/** Walkable surfaces: you stand on them rather than bump into them. */
export const isSurface = (k: PieceKind) => SURFACE_SHAPES.includes(shapeOf(k));
/** Anything with a sloped top you can walk up. */
export const isSlope = (k: PieceKind) => ['ramp', 'roof', 'roof_steep'].includes(shapeOf(k));
export const isRoof = (k: PieceKind) => shapeOf(k) === 'roof' || shapeOf(k) === 'roof_steep';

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
  const shape = shapeOf(k);
  if (shape === 'beam') return 'beam';
  if (onEdge(k)) return 'edge';
  if (shape === 'floor' || shape === 'ramp') return 'cell';
  if (isRoof(k)) return 'roof';
  if (shape === 'pillar') return 'pillar';
  return 'machine';
}

export function samePlacement(a: PlacedPiece, b: PlacedPiece): boolean {
  return slot(a.kind) === slot(b.kind) && a.x === b.x && a.z === b.z && (!onEdge(a.kind) || a.rot % 2 === b.rot % 2);
}

/** Height of a piece's solid body. */
export function pieceHeight(k: PieceKind): number {
  switch (shapeOf(k)) {
    case 'floor': return 0.2;
    case 'half_wall': return 1.3;
    case 'ramp': return WALL_HEIGHT;
    case 'roof': case 'gable': return ROOF_RISE;
    case 'roof_steep': return ROOF_STEEP_RISE;
    case 'beam': return BEAM_THICKNESS;
    case 'pillar': case 'wall': case 'window': case 'door': case 'spikes': return WALL_HEIGHT;
    case 'object':
      if (k === 'pylon') return 4;
      return ['bed', 'table', 'chest', 'grow_plot', 'sled', 'chair', 'rug', 'shelf', 'battery'].includes(k) ? 0.9 : 1.8;
  }
}

/** Where the body starts above the piece's build height: beams hang at the top of a wall's height. */
export function pieceBottom(k: PieceKind): number {
  return shapeOf(k) === 'beam' ? WALL_HEIGHT - BEAM_THICKNESS : 0;
}

/** How much a slope climbs across its cell. */
export function slopeRise(k: PieceKind): number {
  const shape = shapeOf(k);
  return shape === 'roof' ? ROOF_RISE : shape === 'roof_steep' ? ROOF_STEEP_RISE : WALL_HEIGHT;
}

/**
 * Axis-aligned half extents (x, z) of the footprint. `solid` says whether bodies collide with it
 * (walkable surfaces and the sled do not). Doors report their closed extents; callers skip open doors.
 */
export function pieceFootprint(pc: PlacedPiece): { hx: number; hz: number; solid: boolean } {
  const k = pc.kind;
  // Beams hang overhead: you walk under them.
  if (onEdge(k)) return pc.rot % 2 === 0 ? { hx: GRID / 2, hz: 0.15, solid: shapeOf(k) !== 'beam' } : { hx: 0.15, hz: GRID / 2, solid: shapeOf(k) !== 'beam' };
  if (isSurface(k)) return { hx: GRID / 2, hz: GRID / 2, solid: false };
  if (shapeOf(k) === 'pillar') return { hx: 0.2, hz: 0.2, solid: true };
  if (k === 'rug') return { hx: 1.0, hz: 0.7, solid: false };
  if (k === 'grow_plot') return { hx: 0.9, hz: 0.9, solid: false };
  if (k === 'sled') return { hx: 0.9, hz: 0.9, solid: false };
  if (k === 'bed') return pc.rot % 2 === 0 ? { hx: 0.6, hz: 1.0, solid: true } : { hx: 1.0, hz: 0.6, solid: true };
  if (k === 'portal') return pc.rot % 2 === 0 ? { hx: 1.0, hz: 0.3, solid: true } : { hx: 0.3, hz: 1.0, solid: true };
  if (['lamp', 'banner', 'banner_forest', 'banner_frost', 'trophy_stand', 'pylon'].includes(k)) return { hx: 0.25, hz: 0.25, solid: true };
  if (k === 'solar_panel') return { hx: 0.9, hz: 0.9, solid: true };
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
  return baseY + ((along + h) / GRID) * slopeRise(piece.kind);
}

export function damagePiece(hp: number, damage: number): number {
  return Math.max(0, hp - damage);
}

// ---------- structural integrity ----------

/** Fraction of support kept per step: [vertical (resting on what's below), horizontal (hanging off a side)]. */
const SUPPORT_KEEP: Record<Material, [number, number]> = {
  composite: [0.95, 0.7],
  timber: [1, 0.85],
  ironite: [1, 0.92],
  glass: [0.9, 0.6],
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
  const y0 = n.y + pieceBottom(n.piece.kind);
  return { x0: n.piece.x - f.hx, x1: n.piece.x + f.hx, y0, y1: y0 + pieceHeight(n.piece.kind), z0: n.piece.z - f.hz, z1: n.piece.z + f.hz };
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
      // Load through a pole travels as well as that pole's material allows.
      const pole = [nodes[j], nodes[best]].find((n) => shapeOf(n.piece.kind) === 'pillar');
      const [vertical, horizontal] = SUPPORT_KEEP[PIECES[(pole ?? nodes[j]).piece.kind].material];
      const s = support[best] * (restsOn ? vertical : horizontal);
      if (s > support[j]) support[j] = s;
    }
  }
  return support;
}

// ---------- comfort ----------

/** 1 + one point per distinct comfort category among `pieces` (the working pieces in a room). */
export function comfortLevel(pieces: PlacedPiece[]): number {
  const kinds = new Set<string>();
  for (const pc of pieces) {
    const c = PIECE_DEFS[pc.kind].comfort;
    if (c) kinds.add(c);
  }
  return 1 + kinds.size;
}
