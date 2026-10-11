// Timed processing stations (smelter, stove) and storage chests. Pure state + step functions.
import { add, count, type Inventory, type Item } from './items';

// ---------- smelter ----------

export const SMELTS: Partial<Record<Item, Item>> = {
  ferrite: 'ferrite_bar',
  stannite: 'stannite_bar',
  salvage: 'ironite',
  argentite_ore: 'argentite',
};
export const SMELT_SECONDS = 15;
export const SMELTER_MAX_ORE = 10;
export const SMELTER_MAX_FUEL = 20;
/** Sporewood burns hot enough to smelt; one log per ore. */
export const SMELTER_FUEL: Item = 'sporewood';

export interface SmelterState {
  kind: 'smelter';
  queue: Item[];
  fuel: number;
  timer: number;
  output: Inventory;
}

export function newSmelter(): SmelterState {
  return { kind: 'smelter', queue: [], fuel: 0, timer: 0, output: {} };
}

export function canSmelt(item: Item): boolean {
  return item in SMELTS;
}

export function stepSmelter(s: SmelterState, dt: number): SmelterState {
  if (s.queue.length === 0 || s.fuel <= 0) return s.timer === 0 ? s : { ...s, timer: 0 };
  let timer = s.timer + dt;
  let { queue, fuel, output } = s;
  while (timer >= SMELT_SECONDS && queue.length > 0 && fuel > 0) {
    timer -= SMELT_SECONDS;
    const ore = queue[0];
    const bar = SMELTS[ore];
    if (!bar) throw new Error(`stepSmelter: ${ore} is not smeltable`);
    queue = queue.slice(1);
    fuel -= 1;
    output = add(output, bar, 1);
  }
  if (queue.length === 0 || fuel <= 0) timer = 0;
  return { ...s, queue, fuel, timer, output };
}

// ---------- stove ----------

export const COOKS: Partial<Record<Item, Item>> = {
  protein: 'seared_protein',
  frost_meat: 'frost_jerky',
};
export const COOK_SECONDS = 20;
/** Left on the heat this long after it's done, it chars. */
export const BURN_SECONDS = 25;
export const STOVE_SLOTS = 3;

export interface CookSlot {
  item: Item;
  t: number;
}

export interface StoveState {
  kind: 'stove';
  slots: CookSlot[];
}

export function newStove(): StoveState {
  return { kind: 'stove', slots: [] };
}

export function canCook(item: Item): boolean {
  return item in COOKS;
}

export function stepStove(s: StoveState, dt: number): StoveState {
  if (s.slots.length === 0) return s;
  return { ...s, slots: s.slots.map((c) => ({ ...c, t: c.t + dt })) };
}

export type CookStage = 'raw' | 'done' | 'burnt';

export function cookStage(c: CookSlot): CookStage {
  if (c.t >= COOK_SECONDS + BURN_SECONDS) return 'burnt';
  return c.t >= COOK_SECONDS ? 'done' : 'raw';
}

/** Take everything that is done or burnt off the heat. */
export function collectStove(s: StoveState): { state: StoveState; items: Inventory } {
  let items: Inventory = {};
  const left: CookSlot[] = [];
  for (const c of s.slots) {
    const stage = cookStage(c);
    if (stage === 'raw') left.push(c);
    else {
      const cooked = COOKS[c.item];
      if (!cooked) throw new Error(`collectStove: ${c.item} is not cookable`);
      items = add(items, stage === 'done' ? cooked : 'charred_meat', 1);
    }
  }
  return { state: { ...s, slots: left }, items };
}

// ---------- chests ----------

export const CHEST_MAX_KINDS = 16;

export interface ChestState {
  kind: 'chest';
  inventory: Inventory;
}

export function newChest(): ChestState {
  return { kind: 'chest', inventory: {} };
}

/** Move `qty` of `item` from one inventory to another, respecting a destination kind cap. */
export function transfer(
  from: Inventory,
  to: Inventory,
  item: Item,
  qty: number,
  maxKinds = Infinity,
): { ok: true; from: Inventory; to: Inventory } | { ok: false; reason: string } {
  const have = count(from, item);
  if (qty <= 0 || have < qty) return { ok: false, reason: `Only ${have} to move` };
  if (count(to, item) === 0 && Object.keys(to).length >= maxKinds) return { ok: false, reason: 'Chest is full' };
  const nextFrom = { ...from };
  if (have === qty) delete nextFrom[item];
  else nextFrom[item] = have - qty;
  return { ok: true, from: nextFrom, to: add(to, item, qty) };
}

// ---------- heater ----------

export const HEATER_FUEL: Item = 'biomass';
export const HEATER_MAX_FUEL = 20;
/** One unit of biomass burns this long. */
export const HEATER_BURN_SECONDS = 60;

export interface HeaterState {
  kind: 'heater';
  fuel: number;
  /** Seconds left on the unit currently burning. */
  burn: number;
}

export function newHeater(): HeaterState {
  return { kind: 'heater', fuel: 2, burn: 0 };
}

export function heaterLit(h: HeaterState): boolean {
  return h.burn > 0 || h.fuel > 0;
}

export function stepHeater(h: HeaterState, dt: number): HeaterState {
  let { fuel, burn } = h;
  burn -= dt;
  while (burn <= 0 && fuel > 0) {
    fuel -= 1;
    burn += HEATER_BURN_SECONDS;
  }
  return { ...h, fuel, burn: Math.max(0, burn) };
}

// ---------- grow plot ----------

export const CROPS: Partial<Record<Item, { yield: Item; qty: number; seconds: number }>> = {
  tuber: { yield: 'tuber', qty: 3, seconds: 360 },
  spore_seed: { yield: 'spore_seed', qty: 3, seconds: 360 },
  glowberry: { yield: 'glowberry', qty: 6, seconds: 300 },
};

export interface PlotState {
  kind: 'plot';
  crop: Item | null;
  t: number;
}

export function newPlot(): PlotState {
  return { kind: 'plot', crop: null, t: 0 };
}

export function canPlant(item: Item): boolean {
  return item in CROPS;
}

export function stepPlot(s: PlotState, dt: number): PlotState {
  return s.crop === null ? s : { ...s, t: s.t + dt };
}

export function plotRipe(s: PlotState): boolean {
  if (s.crop === null) return false;
  const crop = CROPS[s.crop];
  if (!crop) throw new Error(`plotRipe: ${s.crop} is not a crop`);
  return s.t >= crop.seconds;
}

// ---------- portal & sled ----------

export const PORTAL_TAG_MAX = 16;

export interface PortalState {
  kind: 'portal';
  tag: string;
}

export interface SledState {
  kind: 'sled';
  heading: number;
}

export type PieceState = SmelterState | StoveState | ChestState | HeaterState | PlotState | PortalState | SledState;

/** The state a freshly built piece starts with, or undefined for stateless pieces. */
export function initialState(kind: string): PieceState | undefined {
  switch (kind) {
    case 'smelter': return newSmelter();
    case 'stove': return newStove();
    case 'chest': return newChest();
    case 'heater': return newHeater();
    case 'grow_plot': return newPlot();
    case 'portal': return { kind: 'portal', tag: '' };
    case 'sled': return { kind: 'sled', heading: 0 };
    default: return undefined;
  }
}
