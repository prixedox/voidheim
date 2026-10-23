// Stackable items: names, weights, teleport rules, and inventory math. Pure data + functions.

export interface ItemDef {
  name: string;
  /** Carry weight per unit. */
  weight: number;
  /** Metals and ores can't pass through portals (Valheim's rule): they must travel overland. */
  noTeleport?: true;
}

const def = (name: string, weight: number, noTeleport = false): ItemDef => (noTeleport ? { name, weight, noTeleport: true } : { name, weight });

export const ITEMS = {
  // Drift Plains
  biomass: def('Biomass', 0.5),
  regolith: def('Regolith', 1),
  flint: def('Shard Flint', 0.5),
  hide: def('Drifter Hide', 1),
  chitin: def('Chitin', 0.5),
  protein: def('Raw Protein', 0.5),
  glowberry: def('Glowberries', 0.1),
  trophy_drifter: def('Drifter Trophy', 1),
  trophy_skitter: def('Skitter Trophy', 1),
  mandible: def("Mother's Mandible", 2),
  // Spore Forest
  sporewood: def('Sporewood', 1),
  ferrite: def('Ferrite Ore', 2, true),
  stannite: def('Stannite Ore', 2, true),
  ferrite_bar: def('Ferrite Ingot', 2, true),
  stannite_bar: def('Stannite Ingot', 2, true),
  duralloy: def('Duralloy Bar', 2, true),
  oxyfern: def('Oxyfern', 0.2),
  resin: def('Spore Resin', 0.3),
  spore_seed: def('Spore Seed', 0.1),
  ancient_spore: def('Ancient Spore', 0.5),
  spore_key: def('Spore Key', 0.5),
  trophy_sporeling: def('Sporeling Trophy', 1),
  trophy_brute: def('Brute Trophy', 1),
  trophy_stalker: def('Stalker Trophy', 1),
  warden_heart: def('Warden Heart', 2),
  // Acid Marsh
  salvage: def('Salvage', 2, true),
  ironite: def('Ironite Bar', 2, true),
  bog_moss: def('Bog Moss', 0.2),
  ooze: def('Ooze', 0.5),
  tuber: def('Marsh Tuber', 0.3),
  fossil_bone: def('Fossil Bone', 0.5),
  leviathan_gland: def('Leviathan Gland', 2),
  trophy_leech: def('Leech Trophy', 1),
  trophy_blob: def('Blob Trophy', 1),
  trophy_husk: def('Husk Trophy', 1),
  sentinel_core: def('Sentinel Core', 3),
  // Frost Peaks
  argentite_ore: def('Argentite Ore', 2, true),
  argentite: def('Argentite Bar', 2, true),
  obsidian: def('Obsidian', 1),
  frost_pelt: def('Frost Pelt', 1),
  frost_meat: def('Frost Meat', 0.5),
  wyrm_egg: def('Wyrm Egg', 8, true),
  wyrm_scale: def('Wyrm Scale', 3),
  trophy_ice_stalker: def('Ice Stalker Trophy', 1),
  trophy_golem: def('Golem Trophy', 2),
  matriarch_fang: def('Matriarch Fang', 1),
  // Shard Wastes
  crystal: def('Void Crystal', 1, true),
  shardback_plate: def('Shardback Plate', 1),
  shard_totem: def('Shard Totem', 1),
  trophy_shardback: def('Shardback Trophy', 1),
  trophy_scavenger: def('Scavenger Trophy', 1),
  hive_core: def('Hive Core', 3),
  tyrant_carapace: def('Tyrant Carapace', 4),
  // Food and consumables
  medkit: def('Medkit', 0.5),
  seared_protein: def('Seared Protein', 0.5),
  charred_meat: def('Charred Meat', 0.5),
  ration: def('Protein Ration', 0.5),
  stim_gel: def('Stim Gel', 0.5),
  tuber_mash: def('Tuber Mash', 0.5),
  marsh_stew: def('Marsh Stew', 0.5),
  frost_jerky: def('Frost Jerky', 0.5),
  spore_cake: def('Spore Cake', 0.5),
  crystal_tart: def('Crystal Tart', 0.5),
  o2_canister: def('O2 Canister', 1),
  antitox: def('Antitox Gel', 0.5),
  bean_stew: def('Bean Stew', 0.5),
  fern_wrap: def('Fern Wrap', 0.5),
  frostcap_soup: def('Frostcap Soup', 0.5),
  pelt_hotpot: def('Pelt Hotpot', 0.5),
  ember_chili: def('Ember Chili', 0.5),
  void_noodles: def('Void Noodles', 0.5),
  // Crops (each replants itself in a grow plot)
  sunroot: def('Sunroot', 0.2),
  violet_bean: def('Violet Bean', 0.1),
  bog_rice: def('Bog Rice', 0.1),
  frostcap: def('Frostcap', 0.2),
  ember_pepper: def('Ember Pepper', 0.1),
  // Processing
  carbon: def('Carbon', 0.5),
  // Brewing: bases ferment into tonics
  base_healing: def('Healing Brew Base', 4),
  base_greater: def('Greater Healing Base', 4),
  base_vigor: def('Vigor Brew Base', 4),
  base_frost: def('Frost Ward Base', 4),
  base_antitox: def('Antitox Base', 4),
  base_burden: def('Burden Brew Base', 4),
  healing_tonic: def('Healing Tonic', 0.5),
  greater_tonic: def('Greater Healing Tonic', 0.5),
  vigor_tonic: def('Vigor Tonic', 0.5),
  frost_ward: def('Frost Ward Tonic', 0.5),
  burden_tonic: def('Burden Tonic', 0.5),
  // Trade
  data_chip: def('Data Chip', 0),
  relic: def('Precursor Relic', 1),
  void_pearl: def('Void Pearl', 0.5),
  grav_coil: def('Grav Coil', 1),
  saddle: def('Saddle', 4),
  // Ammo
  flint_bolt: def('Flint Bolt', 0.1),
  ironite_bolt: def('Ironite Bolt', 0.1),
} as const satisfies Record<string, ItemDef>;

export type Item = keyof typeof ITEMS;
export type Inventory = Partial<Record<Item, number>>;
export type Cost = Partial<Record<Item, number>>;

export function isItem(id: string): id is Item {
  return id in ITEMS;
}

export function itemName(item: Item): string {
  return ITEMS[item].name;
}

export function count(inv: Inventory, item: Item): number {
  return inv[item] ?? 0;
}

export function add(inv: Inventory, item: Item, qty: number): Inventory {
  if (qty <= 0) throw new Error(`add: qty must be positive, got ${qty} for ${item}`);
  return { ...inv, [item]: count(inv, item) + qty };
}

export function canAfford(inv: Inventory, cost: Cost): boolean {
  return (Object.keys(cost) as Item[]).every((item) => count(inv, item) >= (cost[item] ?? 0));
}

/** Removes `cost`; items that hit zero are dropped from the inventory. */
export function pay(inv: Inventory, cost: Cost): Inventory {
  if (!canAfford(inv, cost)) throw new Error(`pay: cannot afford ${formatCost(cost)}`);
  const next = { ...inv };
  for (const item of Object.keys(cost) as Item[]) {
    const left = count(inv, item) - (cost[item] ?? 0);
    if (left > 0) next[item] = left;
    else delete next[item];
  }
  return next;
}

export function refund(inv: Inventory, cost: Cost): Inventory {
  let next = inv;
  for (const item of Object.keys(cost) as Item[]) {
    const qty = cost[item] ?? 0;
    if (qty > 0) next = add(next, item, qty);
  }
  return next;
}

export function merge(a: Inventory, b: Inventory): Inventory {
  return refund(a, b);
}

export function formatCost(cost: Cost): string {
  return (Object.keys(cost) as Item[]).map((item) => `${cost[item]} ${ITEMS[item].name}`).join(', ');
}

export function inventoryWeight(inv: Inventory): number {
  let w = 0;
  for (const item of Object.keys(inv) as Item[]) w += count(inv, item) * ITEMS[item].weight;
  return w;
}

/** Items in `inv` that block portal travel. */
export function blocksTeleport(inv: Inventory): Item[] {
  return (Object.keys(inv) as Item[]).filter((i) => count(inv, i) > 0 && 'noTeleport' in ITEMS[i]);
}

/** Scale a cost (for upgrades), rounding each line up so nothing becomes free. */
export function scaleCost(cost: Cost, factor: number): Cost {
  const out: Cost = {};
  for (const item of Object.keys(cost) as Item[]) out[item] = Math.max(1, Math.ceil((cost[item] ?? 0) * factor));
  return out;
}
