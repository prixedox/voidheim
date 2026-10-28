// Recipes, crafting stations and gear upgrade/repair rules. Pure.
import { add, canAfford, formatCost, pay, scaleCost, type Cost, type Item } from './items';
import { GEAR, maxDurability, nextInLine, previousInLine, type GearId } from './gear';
import { addGear, findGear, MAX_O2_TANKS, repairGear, replaceGear, SUIT_MODULES, type Progress, type SuitModule } from './progress';
import { recipeTech, recipeUnlocked, TECH_NODES } from './research';

export type StationKind = 'fabricator' | 'stove' | 'forge';
export const STATION_NAMES: Record<StationKind, string> = { fabricator: 'Fabricator', stove: 'Stove', forge: 'Crystal Forge' };
/** The stove's level 2 is a Cooking Pot within reach. */
export const STATION_MAX_LEVEL: Record<StationKind, number> = { fabricator: 4, stove: 2, forge: 3 };
/** Level of each station within reach; 0 when none is near. */
export type StationLevels = Record<StationKind, number>;

export type RecipeOutput =
  | { kind: 'gear'; gear: GearId }
  | { kind: 'item'; item: Item; qty: number }
  | { kind: 'o2tank'; tank: number }
  | { kind: 'module'; module: SuitModule };

export interface Recipe {
  id: string;
  name: string;
  description: string;
  station: StationKind;
  level: number;
  cost: Cost;
  output: RecipeOutput;
}

const gear = (id: GearId, station: StationKind, level: number, cost: Cost): Recipe => ({
  id, name: GEAR[id].name, description: GEAR[id].description, station, level, cost, output: { kind: 'gear', gear: id },
});
const item = (id: Item, name: string, description: string, station: StationKind, level: number, cost: Cost, qty = 1): Recipe => ({
  id, name, description, station, level, cost, output: { kind: 'item', item: id, qty },
});
const tank = (n: number, cost: Cost, level: number): Recipe => ({
  id: `o2tank_${n}`, name: `Life Support Mk ${n}`, description: `+50 max oxygen (tier ${n} of ${MAX_O2_TANKS}).`,
  station: 'fabricator', level, cost, output: { kind: 'o2tank', tank: n },
});
const suitModule = (m: SuitModule, level: number, cost: Cost): Recipe => ({
  id: m, name: SUIT_MODULES[m].name, description: SUIT_MODULES[m].description, station: 'fabricator', level, cost, output: { kind: 'module', module: m },
});

export const RECIPES: Recipe[] = [
  // Fabricator L1 — plains
  gear('multitool', 'fabricator', 1, { regolith: 3, biomass: 2 }),
  gear('terraformer', 'fabricator', 1, { regolith: 6, flint: 4, biomass: 2 }),
  gear('shard_club', 'fabricator', 1, { regolith: 4, flint: 4 }),
  gear('flint_spear', 'fabricator', 1, { biomass: 4, flint: 6 }),
  gear('hide_cape', 'fabricator', 1, { hide: 4, chitin: 2 }),
  gear('bolt_caster', 'fabricator', 1, { biomass: 8, chitin: 6, flint: 4 }),
  item('flint_bolt', 'Flint Bolts ×10', 'Ammo for the Bolt Caster.', 'fabricator', 1, { biomass: 2, flint: 3 }, 10),
  gear('hide_hood', 'fabricator', 1, { hide: 4, chitin: 2 }),
  gear('hide_vest', 'fabricator', 1, { hide: 6, chitin: 2 }),
  gear('hide_leggings', 'fabricator', 1, { hide: 5, chitin: 2 }),
  item('medkit', 'Medkit', 'Heals 45 health (Q).', 'fabricator', 1, { biomass: 4, chitin: 1 }),
  gear('mandible_pick', 'fabricator', 1, { mandible: 1, regolith: 6, biomass: 4 }),
  // Fabricator L2 — forest
  item('duralloy', 'Duralloy Bar ×2', 'Alloy two ferrite ingots with one stannite ingot.', 'fabricator', 2, { ferrite_bar: 2, stannite_bar: 1 }, 2),
  gear('duralloy_axe', 'fabricator', 2, { duralloy: 4, sporewood: 4 }),
  gear('duralloy_pick', 'fabricator', 2, { duralloy: 6, sporewood: 3 }),
  gear('duralloy_blade', 'fabricator', 2, { duralloy: 8, sporewood: 2, hide: 2 }),
  gear('plasma_pistol', 'fabricator', 2, { duralloy: 4, stannite_bar: 2, resin: 2 }),
  gear('spore_cape', 'fabricator', 2, { hide: 3, resin: 4, ancient_spore: 1 }),
  item('saddle', 'Saddle', 'Lets you ride a tamed Dune Runner.', 'fabricator', 2, { hide: 6, ferrite_bar: 2, resin: 2 }),
  gear('duralloy_mace', 'fabricator', 2, { duralloy: 8, sporewood: 4 }),
  gear('mycelial_maul', 'fabricator', 2, { duralloy: 6, sporewood: 6, warden_heart: 1 }),
  gear('duralloy_buckler', 'fabricator', 2, { duralloy: 6, sporewood: 6 }),
  gear('duralloy_helm', 'fabricator', 2, { duralloy: 5, hide: 2 }),
  gear('duralloy_plate', 'fabricator', 2, { duralloy: 8, hide: 2 }),
  gear('duralloy_greaves', 'fabricator', 2, { duralloy: 6, hide: 2 }),
  tank(1, { duralloy: 4, resin: 4 }, 2),
  suitModule('jetpack', 2, { duralloy: 6, stannite_bar: 2, resin: 4 }),
  suitModule('servo', 2, { duralloy: 4, ferrite_bar: 2, hide: 2 }),
  gear('cargo_belt', 'fabricator', 2, { hide: 4, ferrite_bar: 2, grav_coil: 1 }),
  item('o2_canister', 'O2 Canister', 'Restores 60 oxygen instantly (use from inventory).', 'fabricator', 2, { duralloy: 1, oxyfern: 3 }),
  // Fabricator L3 — marsh
  gear('ironite_pick', 'fabricator', 3, { ironite: 8, sporewood: 4 }),
  gear('ironite_sword', 'fabricator', 3, { ironite: 10, sporewood: 2, hide: 2 }),
  gear('ironite_maul', 'fabricator', 3, { ironite: 16, sporewood: 6 }),
  gear('ironite_lance', 'fabricator', 3, { ironite: 12, sporewood: 6 }),
  gear('sentinel_harpoon', 'fabricator', 3, { ironite: 8, sporewood: 4, sentinel_core: 1 }),
  gear('ironite_atgeir', 'fabricator', 3, { ironite: 12, sporewood: 6 }),
  gear('ironite_crossbow', 'fabricator', 3, { ironite: 8, sporewood: 4, hide: 2 }),
  gear('beam_cutter', 'fabricator', 3, { ironite: 6, stannite_bar: 2, ooze: 2 }),
  gear('tower_shield', 'fabricator', 3, { ironite: 12, sporewood: 8 }),
  gear('ironite_helm', 'fabricator', 3, { ironite: 8, hide: 2 }),
  gear('ironite_plate', 'fabricator', 3, { ironite: 14, hide: 2 }),
  gear('ironite_greaves', 'fabricator', 3, { ironite: 10, hide: 2 }),
  gear('filter_mask', 'fabricator', 3, { ironite: 2, bog_moss: 10, ooze: 4 }),
  gear('resonator', 'fabricator', 3, { leviathan_gland: 1, ironite: 4 }),
  item('ironite_bolt', 'Ironite Bolts ×10', 'Heavy ammo for the Bolt Caster.', 'fabricator', 3, { ironite: 1, sporewood: 2 }, 10),
  tank(2, { ironite: 6, ooze: 6 }, 3),
  item('fuel_cell', 'Fuel Cells ×2', 'Shuttle fuel: one per flight on the surface, two to reach orbit.', 'fabricator', 3, { biomass: 6, resin: 2, ooze: 2 }, 2),
  suitModule('grapple', 3, { ironite: 6, hide: 4, resin: 2 }),
  suitModule('deep_scanner', 3, { ironite: 2, ooze: 4, chitin: 6 }),
  // Fabricator L4 — frost
  gear('argentite_blade', 'fabricator', 4, { argentite: 10, sporewood: 2, frost_pelt: 2 }),
  gear('arc_rifle', 'fabricator', 4, { argentite: 6, ironite: 4, obsidian: 2 }),
  gear('fang_blade', 'fabricator', 4, { argentite: 8, frost_pelt: 2, matriarch_fang: 1 }),
  gear('pelt_cape', 'fabricator', 4, { frost_pelt: 4, hide: 2 }),
  gear('argentite_pick', 'fabricator', 4, { argentite: 8, ironite: 4 }),
  gear('thermal_cloak', 'fabricator', 4, { frost_pelt: 6, argentite: 2 }),
  gear('frost_helm', 'fabricator', 4, { argentite: 8, frost_pelt: 2 }),
  gear('frost_plate', 'fabricator', 4, { argentite: 14, frost_pelt: 4 }),
  gear('frost_greaves', 'fabricator', 4, { argentite: 10, frost_pelt: 3 }),
  tank(3, { argentite: 6, obsidian: 6 }, 4),
  // Crystal Forge — wastes
  gear('crystal_lance', 'forge', 1, { crystal: 10, argentite: 4, shardback_plate: 4 }),
  gear('void_blade', 'forge', 1, { crystal: 10, argentite: 4, obsidian: 4 }),
  gear('tyrant_aegis', 'forge', 1, { crystal: 8, shardback_plate: 4, tyrant_carapace: 1 }),
  gear('shard_cape', 'forge', 1, { shardback_plate: 3, hide: 3 }),
  gear('crystal_helm', 'forge', 1, { crystal: 8, shardback_plate: 4 }),
  gear('crystal_plate', 'forge', 1, { crystal: 14, shardback_plate: 6 }),
  gear('crystal_greaves', 'forge', 1, { crystal: 10, shardback_plate: 5 }),
  // Stove — meals (raw meat cooks on the stove top, see stations.ts). Level 2 needs a Cooking Pot nearby.
  item('ration', 'Protein Ration ×2', 'Plains food: balanced.', 'stove', 1, { seared_protein: 2, glowberry: 4 }, 2),
  item('stim_gel', 'Stim Gel ×2', 'Forest food: stamina.', 'stove', 1, { biomass: 3, glowberry: 6 }, 2),
  item('bean_stew', 'Bean Stew ×2', 'Forest food: health.', 'stove', 1, { violet_bean: 4, seared_protein: 1 }, 2),
  item('fern_wrap', 'Fern Wrap ×2', 'Forest food: balanced.', 'stove', 1, { oxyfern: 3, sunroot: 2, seared_protein: 1 }, 2),
  item('tuber_mash', 'Tuber Mash ×2', 'Marsh food: health.', 'stove', 2, { tuber: 4, resin: 1 }, 2),
  item('spore_cake', 'Spore Cake ×2', 'Marsh food: stamina.', 'stove', 2, { spore_seed: 4, bog_rice: 2, glowberry: 2 }, 2),
  item('marsh_stew', 'Marsh Stew ×2', 'Marsh food: balanced.', 'stove', 2, { seared_protein: 2, tuber: 2, ooze: 1, bog_rice: 1 }, 2),
  item('pelt_hotpot', 'Pelt Hotpot ×2', 'Frost food: health.', 'stove', 2, { frost_jerky: 2, tuber: 2, frostcap: 1 }, 2),
  item('frostcap_soup', 'Frostcap Soup ×2', 'Frost food: stamina.', 'stove', 2, { frostcap: 3, bog_rice: 2 }, 2),
  item('ember_chili', 'Ember Chili ×2', 'Wastes food: health.', 'stove', 2, { seared_protein: 2, ember_pepper: 2, violet_bean: 2 }, 2),
  item('void_noodles', 'Void Noodles ×2', 'Wastes food: stamina.', 'stove', 2, { bog_rice: 3, ember_pepper: 1, crystal: 1 }, 2),
  item('crystal_tart', 'Crystal Tart ×2', 'Wastes food: balanced, the best there is.', 'stove', 2, { frost_jerky: 2, sunroot: 2, crystal: 1 }, 2),
  // Fabricator 2 — suit stims, two doses a batch.
  item('vigor_tonic', 'Vigor Stim ×2', 'Stamina regen boost for 5 minutes.', 'fabricator', 2, { spore_seed: 3, violet_bean: 2, glowberry: 1 }, 2),
  item('antitox', 'Antitox Gel ×2', 'Cures poison and wards it off for 5 minutes.', 'fabricator', 2, { bog_moss: 2, ooze: 1, bog_rice: 1 }, 2),
  item('burden_tonic', 'Burden Stim ×2', '+150 carry weight for 10 minutes.', 'fabricator', 2, { violet_bean: 3, chitin: 3, sunroot: 1 }, 2),
  item('frost_ward', 'Frost Ward Gel ×2', 'No Freezing for 10 minutes.', 'fabricator', 2, { frost_pelt: 1, frostcap: 2, resin: 1 }, 2),
];

export function findRecipe(id: string): Recipe {
  const r = RECIPES.find((x) => x.id === id);
  if (!r) throw new Error(`Unknown recipe "${id}"`);
  return r;
}

export function gearRecipe(id: GearId): Recipe {
  const r = RECIPES.find((x) => x.output.kind === 'gear' && x.output.gear === id);
  if (!r) throw new Error(`Gear "${id}" has no recipe`);
  return r;
}

export type CraftResult = { ok: true; progress: Progress } | { ok: false; reason: string };

function stationProblem(r: { station: StationKind; level: number }, stations: StationLevels): string | null {
  const have = stations[r.station];
  if (have === 0) return `Needs a ${STATION_NAMES[r.station]} nearby`;
  if (r.station === 'stove' && have < r.level) return 'Needs a Cooking Pot next to the stove';
  if (have < r.level) return `Needs ${STATION_NAMES[r.station]} level ${r.level} (this one is level ${have})`;
  return null;
}

export function craft(p: Progress, recipeId: string, stations: StationLevels): CraftResult {
  const r = findRecipe(recipeId);
  if (!recipeUnlocked(p.research, r.id)) return { ok: false, reason: `Research ${TECH_NODES[recipeTech(r.id) as keyof typeof TECH_NODES].name} at a Survey Lab first` };
  const problem = stationProblem(r, stations);
  if (problem) return { ok: false, reason: problem };
  const out = r.output;
  if (out.kind === 'o2tank' && p.o2Tanks !== out.tank - 1) {
    return { ok: false, reason: p.o2Tanks >= out.tank ? 'Suit already has that tank' : `Fit O2 Tank Mk ${out.tank - 1} first` };
  }
  if (out.kind === 'module' && p.modules.includes(out.module)) return { ok: false, reason: 'Suit already has that module' };
  const from = out.kind === 'gear' ? previousInLine(out.gear) : null;
  if (from) return { ok: false, reason: `Refit a ${GEAR[from].name} into it (Upgrade tab)` };
  if (!canAfford(p.inventory, r.cost)) return { ok: false, reason: `Need ${formatCost(r.cost)}` };
  const paid = { ...p, inventory: pay(p.inventory, r.cost) };
  switch (out.kind) {
    case 'gear':
      return { ok: true, progress: addGear(paid, out.gear) };
    case 'item':
      return { ok: true, progress: { ...paid, inventory: add(paid.inventory, out.item, out.qty) } };
    case 'o2tank':
      return { ok: true, progress: { ...paid, o2Tanks: out.tank } };
    case 'module':
      return { ok: true, progress: { ...paid, modules: [...paid.modules, out.module] } };
  }
}

/** Station level needed to bring gear to `quality`. */
export function upgradeLevel(id: GearId, quality: number): number {
  const r = gearRecipe(id);
  return Math.min(STATION_MAX_LEVEL[r.station], r.level + quality - 1);
}

export function upgradeCost(id: GearId): Cost {
  return scaleCost(gearRecipe(id).cost, 0.5);
}

/** Whether a recipe is made by refitting gear you have rather than crafted: later items of a gear line. */
export function isRefit(r: Recipe): boolean {
  return r.output.kind === 'gear' && previousInLine(r.output.gear) !== null;
}

/** Refit line gear into the next item of its line: its recipe, research and station, keeping the uid. */
export function refit(p: Progress, uid: number, stations: StationLevels): CraftResult {
  const g = findGear(p, uid);
  const next = nextInLine(g.id);
  if (!next) return { ok: false, reason: `${GEAR[g.id].name} is the last of its line` };
  const r = gearRecipe(next);
  if (!recipeUnlocked(p.research, r.id)) return { ok: false, reason: `Research ${TECH_NODES[recipeTech(r.id) as keyof typeof TECH_NODES].name} at a Survey Lab first` };
  const problem = stationProblem(r, stations);
  if (problem) return { ok: false, reason: problem };
  if (!canAfford(p.inventory, r.cost)) return { ok: false, reason: `Need ${formatCost(r.cost)}` };
  const paid = { ...p, inventory: pay(p.inventory, r.cost) };
  return { ok: true, progress: replaceGear(paid, { ...g, id: next, quality: 1, durability: maxDurability(GEAR[next], 1) }) };
}

/** Line gear refits into its next item; other gear rises a quality level. */
export function upgrade(p: Progress, uid: number, stations: StationLevels): CraftResult {
  const g = findGear(p, uid);
  if (nextInLine(g.id)) return refit(p, uid, stations);
  const def = GEAR[g.id];
  if (g.quality >= def.maxQuality) return { ok: false, reason: `${def.name} is at its best` };
  const next = g.quality + 1;
  const r = gearRecipe(g.id);
  const problem = stationProblem({ station: r.station, level: upgradeLevel(g.id, next) }, stations);
  if (problem) return { ok: false, reason: problem };
  const cost = upgradeCost(g.id);
  if (!canAfford(p.inventory, cost)) return { ok: false, reason: `Need ${formatCost(cost)}` };
  const paid = { ...p, inventory: pay(p.inventory, cost) };
  return { ok: true, progress: replaceGear(paid, { ...g, quality: next, durability: maxDurability(def, next) }) };
}

/** Repairs are free (Valheim), but need the gear's own station at its crafting level. */
export function repair(p: Progress, uid: number, stations: StationLevels): CraftResult {
  const g = findGear(p, uid);
  const problem = stationProblem(gearRecipe(g.id), stations);
  if (problem) return { ok: false, reason: problem };
  return { ok: true, progress: repairGear(p, uid) };
}
