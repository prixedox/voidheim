// Research: survey data from scanning and from analysing specimens and Apex samples unlocks tech nodes on
// four branches, and nodes unlock recipes and build pieces. Pure.
import { BOSS_IDS, type BossId } from './bosses';
import type { PieceKind } from './build';
import { CREATURES, SPAWNS, type CreatureKind } from './creatures';
import { count, type Inventory, type Item } from './items';
import { NODE_DEFS, type NodeKind } from './nodes';
import type { Biome } from './terrain';

export type Branch = 'weapons' | 'suit' | 'habitat' | 'industry';
export const BRANCH_NAMES: Record<Branch, string> = { weapons: 'Weapons', suit: 'Suit', habitat: 'Habitat', industry: 'Industry' };

export interface TechNode {
  name: string;
  branch: Branch;
  /** 0 is plains tech. Tier t > 0 needs the Apex of tier t − 1 sampled (killed). */
  tier: number;
  /** Survey data it costs; 0 means you start with it. */
  cost: number;
  /** Tech ids (checked when this module loads). */
  requires: string[];
  recipes: string[];
  pieces: PieceKind[];
}

const n = (name: string, branch: Branch, tier: number, cost: number, requires: string[], recipes: string[], pieces: PieceKind[] = []): TechNode => ({
  name, branch, tier, cost, requires, recipes, pieces,
});

/** Data per tier for a node (tier-0 starters are free). */
const C = [10, 20, 30, 50, 70];

export const TECH = {
  // Weapons
  improvised_arms: n('Improvised Arms', 'weapons', 0, 0, [], ['shard_club', 'flint_spear']),
  bolt_caster: n('Bolt Caster', 'weapons', 0, C[0], ['improvised_arms'], ['bolt_caster', 'flint_bolt']),
  duralloy_edges: n('Duralloy Edges', 'weapons', 1, C[1], ['improvised_arms', 'alloys'], ['duralloy_blade', 'duralloy_mace']),
  heavy_duralloy: n('Duralloy Buckler', 'weapons', 1, C[1], ['duralloy_edges'], ['duralloy_buckler']),
  plasma_pistol: n('Plasma Pistol', 'weapons', 1, C[1], ['bolt_caster', 'alloys'], ['plasma_pistol']),
  beam_cutter: n('Beam Cutter', 'weapons', 2, C[2], ['plasma_pistol', 'ironite_tools'], ['beam_cutter']),
  arc_rifle: n('Arc Rifle', 'weapons', 3, C[3], ['beam_cutter', 'blast_furnace'], ['arc_rifle']),
  mycelial_maul: n('Mycelial Maul', 'weapons', 1, C[1], ['duralloy_edges'], ['mycelial_maul']),
  ironite_arms: n('Ironite Arms', 'weapons', 2, C[2], ['duralloy_edges', 'ironite_tools'], ['ironite_sword', 'ironite_maul', 'ironite_lance']),
  polearms_bows: n('Polearms and Crossbows', 'weapons', 2, C[2], ['ironite_arms', 'bolt_caster'], ['ironite_atgeir', 'ironite_crossbow', 'ironite_bolt']),
  sentinel_harpoon: n('Sentinel Harpoon', 'weapons', 2, C[2], ['ironite_arms'], ['sentinel_harpoon']),
  tower_shield: n('Tower Shield', 'weapons', 2, C[2], ['heavy_duralloy', 'ironite_arms'], ['tower_shield']),
  argentite_arms: n('Argentite Arms', 'weapons', 3, C[3], ['ironite_arms', 'blast_furnace'], ['argentite_blade', 'fang_blade']),
  void_weapons: n('Void Weapons', 'weapons', 4, C[4], ['argentite_arms', 'crystal_forge'], ['crystal_lance', 'void_blade', 'tyrant_aegis']),
  // Suit
  hide_lining: n('Hide Suit Lining', 'suit', 0, 0, [], ['hide_hood', 'hide_vest', 'hide_leggings', 'hide_cape']),
  field_medicine: n('Field Medicine', 'suit', 0, 0, [], ['medkit']),
  duralloy_plating: n('Duralloy Plating', 'suit', 1, C[1], ['hide_lining', 'alloys'], ['duralloy_helm', 'duralloy_plate', 'duralloy_greaves']),
  life_support_1: n('Life Support Mk 1', 'suit', 1, C[1], ['field_medicine', 'alloys'], ['o2tank_1', 'o2_canister']),
  jetpack: n('Jetpack', 'suit', 1, C[1], ['life_support_1'], ['jetpack']),
  servo_joints: n('Servo Joints', 'suit', 1, C[1], ['duralloy_plating'], ['servo']),
  spore_mantle: n('Spore Mantle', 'suit', 1, C[1], ['hide_lining'], ['spore_cape']),
  ironite_plating: n('Ironite Plating', 'suit', 2, C[2], ['duralloy_plating', 'ironite_tools'], ['ironite_helm', 'ironite_plate', 'ironite_greaves']),
  filter_mask: n('Filter Mask', 'suit', 2, C[2], ['spore_mantle'], ['filter_mask']),
  life_support_2: n('Life Support Mk 2', 'suit', 2, C[2], ['life_support_1'], ['o2tank_2']),
  grapple: n('Grapple', 'suit', 2, C[2], ['jetpack', 'ironite_tools'], ['grapple']),
  deep_scanner: n('Deep Scanner', 'suit', 2, C[2], ['life_support_1'], ['deep_scanner']),
  resonator: n('Resonator', 'suit', 2, C[2], ['deep_scanner'], ['resonator']),
  thermal_suit: n('Thermal Suit', 'suit', 3, C[3], ['ironite_plating'], ['pelt_cape', 'thermal_cloak']),
  argentite_plating: n('Argentite Plating', 'suit', 3, C[3], ['ironite_plating', 'blast_furnace'], ['frost_helm', 'frost_plate', 'frost_greaves']),
  life_support_3: n('Life Support Mk 3', 'suit', 3, C[3], ['life_support_2'], ['o2tank_3']),
  crystal_plating: n('Crystal Plating', 'suit', 4, C[4], ['argentite_plating', 'crystal_forge'], ['crystal_helm', 'crystal_plate', 'crystal_greaves', 'shard_cape']),
  // Habitat
  shelter: n('Shelter', 'habitat', 0, 0, [], [], ['floor', 'wall', 'half_wall', 'window_wall', 'door', 'ramp', 'roof', 'roof_steep', 'beam', 'chest', 'bed', 'grow_plot']),
  life_support_systems: n('Life Support Systems', 'habitat', 0, 0, [], [], ['generator', 'solar_panel', 'battery', 'pylon', 'airlock', 'lamp']),
  biomass_burner: n('Biomass Burner', 'habitat', 0, C[0], ['life_support_systems'], [], ['biomass_burner']),
  radiation_shielding: n('Radiation Shielding', 'habitat', 0, C[0], ['life_support_systems'], [], ['shield_emitter']),
  comforts: n('Comforts', 'habitat', 0, C[0], ['shelter'], [], ['table', 'chair', 'rug', 'shelf', 'banner', 'heater']),
  defences: n('Defences', 'habitat', 0, C[0], ['shelter'], [], ['spike_wall', 'timber_stakes']),
  timber_construction: n('Timber Construction', 'habitat', 1, C[1], ['shelter'], [], [
    'pillar', 'timber_floor', 'timber_wall', 'timber_half_wall', 'timber_window', 'timber_door', 'timber_stairs', 'timber_roof', 'timber_roof_steep', 'timber_beam',
  ]),
  displays: n('Displays', 'habitat', 1, C[1], ['comforts'], [], ['trophy_stand', 'armor_stand', 'banner_forest', 'banner_frost']),
  teleport_pads: n('Teleport Pads', 'habitat', 1, C[1], ['biomass_burner'], [], ['portal']),
  ironite_construction: n('Ironite Construction', 'habitat', 2, C[2], ['timber_construction', 'ironite_tools'], [], [
    'ironite_floor', 'ironite_wall', 'ironite_half_wall', 'ironite_gate', 'ironite_beam', 'ironite_pole', 'ironite_roof',
  ]),
  bolt_turret: n('Bolt Turret', 'habitat', 2, C[2], ['defences', 'polearms_bows'], [], ['turret']),
  hover_sled: n('Rover', 'habitat', 1, C[1], ['alloys'], [], ['sled']),
  crystal_glass: n('Crystal Glass', 'habitat', 4, C[4], ['ironite_construction', 'crystal_forge'], [], ['glass_wall', 'glass_roof', 'glass_floor']),
  // Industry
  workshop: n('Workshop', 'industry', 0, 0, [], ['multitool', 'terraformer'], ['fabricator', 'tool_rack', 'stove', 'lab']),
  mandible_pick: n('Mandible Pick', 'industry', 0, C[0], ['workshop'], ['mandible_pick']),
  smelting: n('Smelting', 'industry', 0, C[0], ['workshop'], [], ['smelter']),
  alloys: n('Alloys', 'industry', 1, C[1], ['smelting'], ['duralloy', 'duralloy_axe', 'duralloy_pick'], ['power_coupler']),
  fermentation: n('Fermentation', 'industry', 1, C[1], ['workshop'], ['base_healing', 'base_vigor', 'base_antitox', 'base_burden', 'base_frost', 'base_greater'], ['fermenter', 'cooking_pot']),
  cargo: n('Cargo Handling', 'industry', 1, C[1], ['alloys'], ['cargo_belt', 'saddle']),
  ironite_tools: n('Ironite Tools', 'industry', 2, C[2], ['alloys'], ['ironite_pick'], ['precision_lathe', 'kiln']),
  blast_furnace: n('Blast Furnace', 'industry', 3, C[3], ['ironite_tools'], ['argentite_pick'], ['blast_furnace']),
  crystal_forge: n('Crystal Forge', 'industry', 4, C[4], ['blast_furnace'], [], ['forge', 'void_anvil', 'crystal_lens']),
  drills: n('Ore Drills', 'industry', 1, C[1], ['smelting'], [], ['drill']),
  hauler_drones: n('Hauler Drones', 'industry', 2, C[2], ['drills'], [], ['hauler']),
  shuttle_repair: n('Shuttle Repair', 'industry', 2, C[2], ['ironite_tools'], ['fuel_cell'], ['landing_beacon']),
  jump_drive: n('Jump Drive Theory', 'industry', 4, C[4], ['crystal_forge', 'shuttle_repair'], []),
} satisfies Record<string, TechNode>;

export type TechId = keyof typeof TECH;
export const TECH_NODES: Record<TechId, TechNode> = TECH;
export const TECH_IDS = Object.keys(TECH) as TechId[];
export const START_TECH = TECH_IDS.filter((id) => TECH_NODES[id].cost === 0);

/** Which Apex must be sampled before tier t (> 0) tech can be researched. */
export const APEX_FOR_TIER: BossId[] = [BOSS_IDS[0], BOSS_IDS[1], BOSS_IDS[2], BOSS_IDS[3]];

export interface Research {
  /** Unspent survey data. */
  data: number;
  unlocked: TechId[];
  /** Kinds already scanned ("creature:skitter", "node:ferrite", "poi:ruin", "apex:elder"). */
  scanned: string[];
}

export function newResearch(): Research {
  return { data: 0, unlocked: [...START_TECH], scanned: [] };
}

// ---------- what unlocks what ----------

for (const id of TECH_IDS) {
  for (const q of TECH_NODES[id].requires) {
    if (!(q in TECH)) throw new Error(`Tech ${id} requires unknown tech ${q}`);
    if (TECH_NODES[q as TechId].tier > TECH_NODES[id].tier) throw new Error(`Tech ${id} requires ${q}, which is a higher tier`);
  }
}

const RECIPE_TECH = new Map<string, TechId>();
const PIECE_TECH = new Map<PieceKind, TechId>();
for (const id of TECH_IDS) {
  for (const r of TECH_NODES[id].recipes) {
    if (RECIPE_TECH.has(r)) throw new Error(`Recipe ${r} is unlocked by two tech nodes`);
    RECIPE_TECH.set(r, id);
  }
  for (const p of TECH_NODES[id].pieces) {
    if (PIECE_TECH.has(p)) throw new Error(`Piece ${p} is unlocked by two tech nodes`);
    PIECE_TECH.set(p, id);
  }
}

/** The node that unlocks a recipe, or null for recipes anyone can make (meals). */
export function recipeTech(recipeId: string): TechId | null {
  return RECIPE_TECH.get(recipeId) ?? null;
}

export function pieceTech(kind: PieceKind): TechId {
  const t = PIECE_TECH.get(kind);
  if (!t) throw new Error(`No tech node unlocks the ${kind}`);
  return t;
}

export function recipeUnlocked(r: Research, recipeId: string): boolean {
  const t = recipeTech(recipeId);
  return t === null || r.unlocked.includes(t);
}

export function pieceUnlocked(r: Research, kind: PieceKind): boolean {
  return r.unlocked.includes(pieceTech(kind));
}

/** Why a node can't be researched yet, or null if it can. */
export function researchProblem(r: Research, id: TechId, apexSampled: BossId[]): string | null {
  const node = TECH_NODES[id];
  if (r.unlocked.includes(id)) return 'Already researched';
  const missing = (node.requires as TechId[]).filter((q) => !r.unlocked.includes(q));
  if (missing.length) return `Needs ${missing.map((q) => TECH_NODES[q].name).join(', ')}`;
  if (node.tier > 0 && !apexSampled.includes(APEX_FOR_TIER[node.tier - 1])) return `Needs a sample of the tier ${node.tier - 1} Apex`;
  if (r.data < node.cost) return `Needs ${node.cost} data (you have ${r.data})`;
  return null;
}

export function research(r: Research, id: TechId, apexSampled: BossId[]): Research {
  const problem = researchProblem(r, id, apexSampled);
  if (problem) throw new Error(`Can't research ${TECH_NODES[id].name}: ${problem}`);
  return { ...r, data: r.data - TECH_NODES[id].cost, unlocked: [...r.unlocked, id] };
}

// ---------- where data comes from ----------

const BIOME_TIER: Record<Biome, number> = { plains: 0, forest: 1, marsh: 2, frost: 3, wastes: 4, edge: 4 };

/** The tier of the first biome a creature spawns in; dungeon-only creatures count as tier 2. */
export function creatureTier(kind: CreatureKind): number {
  let best = Infinity;
  for (const [biome, s] of Object.entries(SPAWNS) as [Biome, (typeof SPAWNS)[Biome]][]) {
    if ([...s.day, ...s.night].some(([k]) => k === kind)) best = Math.min(best, BIOME_TIER[biome]);
  }
  return best === Infinity ? 2 : best;
}

export type ScanTarget = { kind: 'creature'; creature: CreatureKind } | { kind: 'node'; node: NodeKind } | { kind: 'poi'; poi: string };

export function scanKey(t: ScanTarget): string {
  return t.kind === 'creature' ? `creature:${t.creature}` : t.kind === 'node' ? `node:${t.node}` : `poi:${t.poi}`;
}

/** Data a first scan of this kind of thing gives. */
export function scanValue(t: ScanTarget): number {
  if (t.kind === 'creature') return 10 + 10 * creatureTier(t.creature);
  if (t.kind === 'node') return 5 + 5 * NODE_DEFS[t.node].tier;
  return 15;
}

/** Record a scan: data the first time a kind is seen, nothing after. */
export function scan(r: Research, t: ScanTarget): { research: Research; gained: number } {
  const key = scanKey(t);
  if (r.scanned.includes(key)) return { research: r, gained: 0 };
  const gained = scanValue(t);
  return { research: { ...r, data: r.data + gained, scanned: [...r.scanned, key] }, gained };
}

/** An Apex's sample, uploaded when it dies. */
export function apexSample(boss: BossId): number {
  return 180 + 60 * BOSS_IDS.indexOf(boss);
}

/** Specimens a Lab can take apart for data: creature specimens, and the relics bosses used to be summoned with. */
export function specimenValue(item: Item): number | null {
  if (item.startsWith('trophy_')) {
    const kind = item.slice('trophy_'.length);
    if (kind in CREATURES) return 8 + 8 * creatureTier(kind as CreatureKind);
  }
  const relics: Partial<Record<Item, number>> = { ancient_spore: 16, fossil_bone: 12, wyrm_egg: 32, shard_totem: 30, lumen_gland: 40 };
  return relics[item] ?? null;
}

/** Analyse one specimen from the inventory at a Lab. */
export function analyse(r: Research, inv: Inventory, item: Item): { research: Research; gained: number } {
  const v = specimenValue(item);
  if (v === null) throw new Error(`A Lab can't analyse ${item}`);
  if (count(inv, item) < 1) throw new Error(`No ${item} to analyse`);
  return { research: { ...r, data: r.data + v }, gained: v };
}
