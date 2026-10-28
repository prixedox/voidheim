// Timed processing stations (smelter, kiln, blast furnace, fermenter, stove), plots, chests, and the state of
// power pieces (burners, batteries). Machines run only while their power network feeds them. Pure.
import { add, count, type Inventory, type Item } from './items';
import type { DrillState, FabQueueState } from './automation';
import type { ReclaimerState } from './reclaim';

// ---------- processors: smelter, kiln, blast furnace, fermenter ----------

export type ProcessorKind = 'smelter' | 'kiln' | 'furnace' | 'fermenter';

export interface ProcessorDef {
  name: string;
  /** Input → output and how many each input makes. */
  recipes: Partial<Record<Item, [Item, number]>>;
  /** Consumed once per input on top of power (the furnace's carbon flux); null needs only power. */
  fuel: Item | null;
  seconds: number;
  maxQueue: number;
  maxFuel: number;
}

export const PROCESSORS: Record<ProcessorKind, ProcessorDef> = {
  smelter: {
    name: 'Smelter', fuel: null, seconds: 15, maxQueue: 10, maxFuel: 0,
    recipes: { ferrite: ['ferrite_bar', 1], stannite: ['stannite_bar', 1], salvage: ['ironite', 1] },
  },
  // Charring sporewood makes the carbon a blast furnace burns.
  kiln: { name: 'Kiln', fuel: null, seconds: 8, maxQueue: 20, maxFuel: 0, recipes: { sporewood: ['carbon', 1] } },
  // Argentite melts only in a blast furnace, with carbon as flux.
  furnace: { name: 'Blast Furnace', fuel: 'carbon', seconds: 20, maxQueue: 10, maxFuel: 20, recipes: { argentite_ore: ['argentite', 1] } },
  fermenter: {
    name: 'Fermenter', fuel: null, seconds: 90, maxQueue: 3, maxFuel: 0,
    recipes: {
      base_healing: ['healing_tonic', 3], base_greater: ['greater_tonic', 3], base_vigor: ['vigor_tonic', 3],
      base_frost: ['frost_ward', 3], base_antitox: ['antitox', 3], base_burden: ['burden_tonic', 3],
    },
  },
};

export interface ProcessorState {
  kind: ProcessorKind;
  queue: Item[];
  fuel: number;
  timer: number;
  output: Inventory;
}

export function newProcessor(kind: ProcessorKind): ProcessorState {
  return { kind, queue: [], fuel: 0, timer: 0, output: {} };
}

export function isProcessor(s: { kind: string }): s is ProcessorState {
  return s.kind in PROCESSORS;
}

export function canProcess(kind: ProcessorKind, item: Item): boolean {
  return item in PROCESSORS[kind].recipes;
}

/** Has work and flux to do it with: it draws power. */
export function processorBusy(s: ProcessorState): boolean {
  return s.queue.length > 0 && (PROCESSORS[s.kind].fuel === null || s.fuel > 0);
}

/** Advance a machine; without power it holds its progress. */
export function stepProcessor(s: ProcessorState, dt: number, powered: boolean): ProcessorState {
  const def = PROCESSORS[s.kind];
  const fuelled = (fuel: number) => def.fuel === null || fuel > 0;
  if (!powered) return s;
  if (s.queue.length === 0 || !fuelled(s.fuel)) return s.timer === 0 ? s : { ...s, timer: 0 };
  let timer = s.timer + dt;
  let { queue, fuel, output } = s;
  while (timer >= def.seconds && queue.length > 0 && fuelled(fuel)) {
    timer -= def.seconds;
    const made = def.recipes[queue[0]];
    if (!made) throw new Error(`${def.name}: ${queue[0]} is not something it processes`);
    queue = queue.slice(1);
    if (def.fuel !== null) fuel -= 1;
    output = add(output, made[0], made[1]);
  }
  if (queue.length === 0 || !fuelled(fuel)) timer = 0;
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

// ---------- power pieces ----------

export const BURNER_FUEL: Item = 'biomass';
export const BURNER_MAX_FUEL = 20;
/** One unit of biomass burns this long. */
export const BURNER_BURN_SECONDS = 45;

export interface BurnerState {
  kind: 'burner';
  fuel: number;
  /** Seconds left on the unit currently burning. */
  burn: number;
}

export function burnerLit(b: BurnerState): boolean {
  return b.burn > 0 || b.fuel > 0;
}

export function stepBurner(b: BurnerState, dt: number): BurnerState {
  let { fuel, burn } = b;
  burn -= dt;
  while (burn <= 0 && fuel > 0) {
    fuel -= 1;
    burn += BURNER_BURN_SECONDS;
  }
  return { ...b, fuel, burn: Math.max(0, burn) };
}

export interface BatteryState {
  kind: 'battery';
  /** Stored energy, kJ. */
  charge: number;
}

// ---------- grow plot ----------

export interface CropDef {
  yield: Item;
  qty: number;
  seconds: number;
  /** Frostcap grows only in the frost; every other crop dies there. */
  frost: boolean;
}

export const CROPS: Partial<Record<Item, CropDef>> = {
  glowberry: { yield: 'glowberry', qty: 6, seconds: 300, frost: false },
  sunroot: { yield: 'sunroot', qty: 3, seconds: 300, frost: false },
  spore_seed: { yield: 'spore_seed', qty: 3, seconds: 360, frost: false },
  violet_bean: { yield: 'violet_bean', qty: 4, seconds: 360, frost: false },
  tuber: { yield: 'tuber', qty: 3, seconds: 360, frost: false },
  bog_rice: { yield: 'bog_rice', qty: 4, seconds: 420, frost: false },
  frostcap: { yield: 'frostcap', qty: 3, seconds: 420, frost: true },
  ember_pepper: { yield: 'ember_pepper', qty: 3, seconds: 480, frost: false },
};

/** Why a crop can't go in the ground here, or null if it can. */
export function plantProblem(item: Item, inFrost: boolean): string | null {
  const crop = CROPS[item];
  if (!crop) return `${item} is not a crop`;
  if (crop.frost && !inFrost) return 'Frostcap only grows in the cold of the Frost Peaks.';
  if (!crop.frost && inFrost) return 'Too cold here: only frostcap grows in the Frost Peaks.';
  return null;
}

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

/** Crops grow only in daylight. */
export function stepPlot(s: PlotState, dt: number, daylight: boolean): PlotState {
  return s.crop === null || !daylight ? s : { ...s, t: s.t + dt };
}

export function plotRipe(s: PlotState): boolean {
  if (s.crop === null) return false;
  const crop = CROPS[s.crop];
  if (!crop) throw new Error(`plotRipe: ${s.crop} is not a crop`);
  return s.t >= crop.seconds;
}

// ---------- turret ----------

/** Bolts a turret accepts, best first, and the damage each deals. */
export const TURRET_AMMO: [Item, number][] = [['ironite_bolt', 32], ['flint_bolt', 18]];
export const TURRET_MAX_AMMO = 100;
export const TURRET_RANGE = 25;
export const TURRET_INTERVAL = 1.4;

export interface TurretState {
  kind: 'turret';
  ammo: Inventory;
}

export function turretAmmo(s: TurretState): number {
  return TURRET_AMMO.reduce((n, [item]) => n + count(s.ammo, item), 0);
}

/** Load up to `n` bolts of `item`; returns how many went in. */
export function loadTurret(s: TurretState, item: Item, n: number): { state: TurretState; loaded: number } {
  if (!TURRET_AMMO.some(([a]) => a === item)) throw new Error(`Turrets don't take ${item}`);
  const loaded = Math.max(0, Math.min(n, TURRET_MAX_AMMO - turretAmmo(s)));
  return { state: { ...s, ammo: add(s.ammo, item, loaded) }, loaded };
}

/** Take the best bolt for one shot, or null when empty. */
export function fireTurret(s: TurretState): { state: TurretState; damage: number } | null {
  const pick = TURRET_AMMO.find(([item]) => count(s.ammo, item) > 0);
  if (!pick) return null;
  const left = count(s.ammo, pick[0]) - 1;
  const ammo = { ...s.ammo };
  if (left === 0) delete ammo[pick[0]];
  else ammo[pick[0]] = left;
  return { state: { ...s, ammo }, damage: pick[1] };
}

// ---------- portal & sled ----------

export const PORTAL_TAG_MAX = 16;

export interface PortalState {
  kind: 'portal';
  tag: string;
}

/** The rover (the piece is still called sled in saves): which way it points and its cargo hold. */
export interface SledState {
  kind: 'sled';
  heading: number;
  cargo: Inventory;
}
export const ROVER_CARGO_KINDS = 4;

export interface BeaconState {
  kind: 'beacon';
  tag: string;
}

export type PieceState =
  | ProcessorState | StoveState | ChestState | BurnerState | BatteryState | PlotState | PortalState | SledState | TurretState | BeaconState
  | DrillState | FabQueueState | ReclaimerState;

/** The state a freshly built piece starts with, or undefined for stateless pieces. */
export function initialState(kind: string): PieceState | undefined {
  switch (kind) {
    case 'smelter': return newProcessor('smelter');
    case 'kiln': return newProcessor('kiln');
    case 'blast_furnace': return newProcessor('furnace');
    case 'fermenter': return newProcessor('fermenter');
    case 'stove': return newStove();
    case 'chest': return newChest();
    case 'biomass_burner': return { kind: 'burner', fuel: 2, burn: 0 };
    case 'battery': return { kind: 'battery', charge: 0 };
    case 'grow_plot': return newPlot();
    case 'portal': return { kind: 'portal', tag: '' };
    case 'turret': return { kind: 'turret', ammo: {} };
    case 'sled': return { kind: 'sled', heading: 0, cargo: {} };
    case 'landing_beacon': return { kind: 'beacon', tag: '' };
    case 'drill': return { kind: 'drill', node: null, hopper: {}, t: 0 };
    case 'reclaimer': return { kind: 'reclaimer', radius: 0 };
    case 'fabricator': return { kind: 'fabqueue', queue: [], t: 0, output: {} };
    default: return undefined;
  }
}

/** Items a piece holds (crate contents, machine input, flux and output, stove food, burner fuel, a planted seed). */
export function stateContents(s: PieceState | undefined): Inventory {
  let inv: Inventory = {};
  const put = (item: Item, n: number) => {
    if (n > 0) inv = add(inv, item, n);
  };
  if (!s) return inv;
  if (s.kind === 'chest') for (const [item, n] of Object.entries(s.inventory) as [Item, number][]) put(item, n);
  if (isProcessor(s)) {
    for (const input of s.queue) put(input, 1);
    const fuel = PROCESSORS[s.kind].fuel;
    if (fuel) put(fuel, s.fuel);
    for (const [item, n] of Object.entries(s.output) as [Item, number][]) put(item, n);
  }
  if (s.kind === 'stove') for (const c of s.slots) put(c.item, 1);
  if (s.kind === 'burner') put(BURNER_FUEL, s.fuel);
  if (s.kind === 'turret') for (const [item, n] of Object.entries(s.ammo) as [Item, number][]) put(item, n);
  if (s.kind === 'plot' && s.crop) put(s.crop, 1);
  if (s.kind === 'sled') for (const [item, n] of Object.entries(s.cargo) as [Item, number][]) put(item, n);
  if (s.kind === 'drill') for (const [item, n] of Object.entries(s.hopper) as [Item, number][]) put(item, n);
  if (s.kind === 'fabqueue') for (const [item, n] of Object.entries(s.output) as [Item, number][]) put(item, n);
  return inv;
}
