// Items, tools, recipes and inventory math. Pure data + functions.

export const ITEMS = {
  biomass: 'Biomass',
  regolith: 'Regolith',
  ferrite: 'Ferrite',
  crystal: 'Void Crystal',
  chitin: 'Chitin',
  protein: 'Raw Protein',
  medkit: 'Medkit',
  ration: 'Protein Ration',
  stim_gel: 'Stim Gel',
  spore_cake: 'Spore Cake',
  mandible: "Mother's Mandible",
  hive_core: 'Hive Core',
} as const;

export type Item = keyof typeof ITEMS;
export type Inventory = Partial<Record<Item, number>>;
export type Cost = Partial<Record<Item, number>>;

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

export function pay(inv: Inventory, cost: Cost): Inventory {
  if (!canAfford(inv, cost)) throw new Error(`pay: cannot afford ${formatCost(cost)}`);
  const next = { ...inv };
  for (const item of Object.keys(cost) as Item[]) next[item] = count(inv, item) - (cost[item] ?? 0);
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

export function formatCost(cost: Cost): string {
  return (Object.keys(cost) as Item[]).map((item) => `${cost[item]} ${ITEMS[item]}`).join(', ');
}

export interface Tool {
  name: string;
  /** Damage per swing against creatures and resource nodes. */
  damage: number;
  /** Highest resource node tier this tool can harvest. */
  tier: number;
  range: number;
}

export const TOOLS = {
  multitool: { name: 'Multitool', damage: 8, tier: 0, range: 2.6 },
  ferrite_drill: { name: 'Ferrite Drill', damage: 16, tier: 1, range: 2.6 },
  plasma_cutter: { name: 'Plasma Cutter', damage: 28, tier: 2, range: 2.8 },
  crystal_lance: { name: 'Crystal Lance', damage: 50, tier: 2, range: 3.3 },
} as const satisfies Record<string, Tool>;

export type ToolId = keyof typeof TOOLS;
export const TOOL_ORDER: ToolId[] = ['multitool', 'ferrite_drill', 'plasma_cutter', 'crystal_lance'];

export const MAX_O2_TANKS = 3;
export const O2_PER_TANK = 50;
export const MEDKIT_HEAL = 45;

export interface Progress {
  inventory: Inventory;
  tools: ToolId[];
  equipped: ToolId;
  o2Tanks: number;
}

export type RecipeOutput =
  | { kind: 'tool'; tool: ToolId }
  | { kind: 'item'; item: Item; qty: number }
  | { kind: 'o2tank' };

export interface Recipe {
  id: string;
  name: string;
  description: string;
  cost: Cost;
  output: RecipeOutput;
}

export const RECIPES: Recipe[] = [
  {
    id: 'ferrite_drill',
    name: 'Ferrite Drill',
    description: 'Tier 1. Mines ferrite veins.',
    cost: { regolith: 10, biomass: 6 },
    output: { kind: 'tool', tool: 'ferrite_drill' },
  },
  {
    id: 'plasma_cutter',
    name: 'Plasma Cutter',
    description: "Tier 2. Cuts void crystal. Needs the Brood Mother's mandible.",
    cost: { ferrite: 10, chitin: 6, mandible: 1 },
    output: { kind: 'tool', tool: 'plasma_cutter' },
  },
  {
    id: 'crystal_lance',
    name: 'Crystal Lance',
    description: 'Long reach, huge damage. Made for queens.',
    cost: { crystal: 8, ferrite: 6, chitin: 8 },
    output: { kind: 'tool', tool: 'crystal_lance' },
  },
  {
    id: 'medkit',
    name: 'Medkit',
    description: `Heals ${MEDKIT_HEAL} health (Q).`,
    cost: { biomass: 4, chitin: 1 },
    output: { kind: 'item', item: 'medkit', qty: 1 },
  },
  {
    id: 'ration',
    name: 'Protein Ration',
    description: 'Food: +25 max health, +10 max stamina for 5 min.',
    cost: { protein: 2, biomass: 2 },
    output: { kind: 'item', item: 'ration', qty: 2 },
  },
  {
    id: 'stim_gel',
    name: 'Stim Gel',
    description: 'Food: +5 max health, +35 max stamina for 5 min.',
    cost: { biomass: 3, regolith: 1 },
    output: { kind: 'item', item: 'stim_gel', qty: 2 },
  },
  {
    id: 'spore_cake',
    name: 'Spore Cake',
    description: 'Food: +45 max health, +25 max stamina for 8 min.',
    cost: { protein: 2, biomass: 4, crystal: 1 },
    output: { kind: 'item', item: 'spore_cake', qty: 2 },
  },
  {
    id: 'o2tank',
    name: 'O2 Tank',
    description: `+${O2_PER_TANK} max oxygen (max ${MAX_O2_TANKS}).`,
    cost: { ferrite: 6, crystal: 1 },
    output: { kind: 'o2tank' },
  },
];

export type CraftResult = { ok: true; progress: Progress } | { ok: false; reason: string };

export function craft(progress: Progress, recipeId: string): CraftResult {
  const recipe = RECIPES.find((r) => r.id === recipeId);
  if (!recipe) return { ok: false, reason: `Unknown recipe "${recipeId}"` };
  const out = recipe.output;
  if (out.kind === 'tool' && progress.tools.includes(out.tool)) {
    return { ok: false, reason: `You already own a ${recipe.name}` };
  }
  if (out.kind === 'o2tank' && progress.o2Tanks >= MAX_O2_TANKS) {
    return { ok: false, reason: 'Suit already holds the maximum O2 tanks' };
  }
  if (!canAfford(progress.inventory, recipe.cost)) {
    return { ok: false, reason: `Need ${formatCost(recipe.cost)}` };
  }
  const inventory = pay(progress.inventory, recipe.cost);
  switch (out.kind) {
    case 'tool':
      return { ok: true, progress: { ...progress, inventory, tools: [...progress.tools, out.tool], equipped: out.tool } };
    case 'item':
      return { ok: true, progress: { ...progress, inventory: add(inventory, out.item, out.qty) } };
    case 'o2tank':
      return { ok: true, progress: { ...progress, inventory, o2Tanks: progress.o2Tanks + 1 } };
  }
}

export function newProgress(): Progress {
  return { inventory: {}, tools: ['multitool'], equipped: 'multitool', o2Tanks: 0 };
}
