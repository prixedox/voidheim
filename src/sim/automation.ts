// Automation: drills that tap ore deposits, hauler drones that move goods between machines and crates, and
// fabricator queues that craft from nearby crates while you're away. Pure.
import { add, canAfford, count, pay, type Inventory, type Item } from './items';
import { NODE_DEFS, type NodeKind } from './nodes';
import { findRecipe } from './recipes';
import { canProcess, CHEST_MAX_KINDS, isProcessor, PROCESSORS, type PieceState } from './stations';

// ---------- drills ----------

/** Seconds per unit of ore. */
export const DRILL_SECONDS = 30;
export const DRILL_HOPPER = 30;
/** The heaviest deposit a drill can tap. */
export const DRILL_TIER = 2;
/** A drill must stand this close to the deposit it taps. */
export const DRILL_REACH = 3;

export interface DrillState {
  kind: 'drill';
  /** The deposit it taps (null when built nowhere useful). */
  node: NodeKind | null;
  hopper: Inventory;
  t: number;
}

/** What a deposit yields to a drill: its main drop, if it's an ore a drill can reach. */
export function drillYield(node: NodeKind): Item | null {
  const def = NODE_DEFS[node];
  if (def.method !== 'mine' || def.tier > DRILL_TIER) return null;
  return def.drops[0]?.item ?? null;
}

function total(inv: Inventory): number {
  return Object.values(inv).reduce((s, n) => s + (n ?? 0), 0);
}

/** Advance a drill; it only works while powered, and stops when the hopper is full. */
export function stepDrill(s: DrillState, dt: number, powered: boolean): DrillState {
  const item = s.node ? drillYield(s.node) : null;
  if (!powered || !item || total(s.hopper) >= DRILL_HOPPER) return s;
  let t = s.t + dt;
  let hopper = s.hopper;
  while (t >= DRILL_SECONDS && total(hopper) < DRILL_HOPPER) {
    t -= DRILL_SECONDS;
    hopper = add(hopper, item, 1);
  }
  return { ...s, hopper, t: total(hopper) >= DRILL_HOPPER ? 0 : t };
}

export function drillBusy(s: DrillState): boolean {
  return s.node !== null && drillYield(s.node) !== null && total(s.hopper) < DRILL_HOPPER;
}

// ---------- fabricator queues ----------

export const FAB_SECONDS = 8;
export const FAB_QUEUE_MAX = 10;
/** A queue takes its materials from crates this close to the fabricator. */
export const FAB_CRATE_RANGE = 20;

export interface FabQueueState {
  kind: 'fabqueue';
  /** Recipe ids, made in order. Only item recipes queue (gear is crafted by hand). */
  queue: string[];
  t: number;
  output: Inventory;
}

export function canQueue(recipeId: string): boolean {
  return findRecipe(recipeId).output.kind === 'item';
}

/**
 * Advance a queue: every FAB_SECONDS the next recipe is paid from the crates (in order) and its product lands
 * in the output. A queue waits, holding its timer, while the crates can't pay.
 */
export function stepFabQueue(s: FabQueueState, crates: Inventory[], dt: number): { state: FabQueueState; crates: Inventory[] } {
  if (s.queue.length === 0) return { state: s.t === 0 ? s : { ...s, t: 0 }, crates };
  let t = s.t + dt;
  let { queue, output } = s;
  let stock = crates;
  while (t >= FAB_SECONDS && queue.length > 0) {
    const r = findRecipe(queue[0]);
    if (r.output.kind !== 'item') throw new Error(`Recipe ${r.id} can't be queued`);
    const paid = payFromCrates(stock, r.cost);
    if (!paid) {
      // Waiting for materials doesn't bank time.
      t = FAB_SECONDS;
      break;
    }
    stock = paid;
    output = add(output, r.output.item, r.output.qty);
    queue = queue.slice(1);
    t -= FAB_SECONDS;
  }
  return { state: { ...s, queue, t: queue.length === 0 ? 0 : t, output }, crates: stock };
}

/** Pay a cost from several crates, taking what each has in turn; null if together they can't. */
export function payFromCrates(crates: Inventory[], cost: Partial<Record<Item, number>>): Inventory[] | null {
  const pooled = crates.reduce((acc, c) => {
    let out = acc;
    for (const [item, n] of Object.entries(c) as [Item, number][]) out = add(out, item, n);
    return out;
  }, {} as Inventory);
  if (!canAfford(pooled, cost)) return null;
  const left = { ...cost };
  return crates.map((c) => {
    const take: Partial<Record<Item, number>> = {};
    for (const [item, need] of Object.entries(left) as [Item, number][]) {
      const n = Math.min(need, count(c, item));
      if (n > 0) {
        take[item] = n;
        left[item] = need - n;
      }
    }
    return Object.keys(take).length ? pay(c, take) : c;
  });
}

// ---------- hauler drones ----------

/** A hauler serves machines and crates within this distance of its pad. */
export const HAUL_RANGE = 60;
export const HAUL_BATCH = 20;

export interface Holder {
  x: number;
  z: number;
  state: PieceState;
}

export interface HaulJob {
  from: number;
  to: number;
  item: Item;
  qty: number;
}

/** What a holder has waiting to be taken away: a drill's hopper, a machine's or fabricator's output. */
function outputOf(s: PieceState): Inventory | null {
  if (s.kind === 'drill') return s.hopper;
  if (s.kind === 'fabqueue') return s.output;
  if (isProcessor(s)) return s.output;
  return null;
}

function crateRoom(s: PieceState, item: Item): boolean {
  return s.kind === 'chest' && (count(s.inventory, item) > 0 || Object.keys(s.inventory).length < CHEST_MAX_KINDS);
}

/**
 * The next job for a hauler at `pad`: first empty outputs into crates (nearest crate with room), then feed
 * machines with room in their queue from crates holding what they process. Null when there's nothing to do.
 */
export function planHaul(holders: Holder[], pad: { x: number; z: number }): HaulJob | null {
  const near = holders.map((h, i) => ({ h, i })).filter(({ h }) => Math.hypot(h.x - pad.x, h.z - pad.z) <= HAUL_RANGE);
  const crates = near.filter(({ h }) => h.state.kind === 'chest');
  for (const { h, i } of near) {
    const out = outputOf(h.state);
    if (!out) continue;
    for (const item of Object.keys(out) as Item[]) {
      const dest = crates.filter((c) => crateRoom(c.h.state, item)).sort((a, b) => Math.hypot(a.h.x - h.x, a.h.z - h.z) - Math.hypot(b.h.x - h.x, b.h.z - h.z))[0];
      if (dest) return { from: i, to: dest.i, item, qty: Math.min(HAUL_BATCH, count(out, item)) };
    }
  }
  for (const { h, i } of near) {
    const s = h.state;
    if (!isProcessor(s)) continue;
    const room = PROCESSORS[s.kind].maxQueue - s.queue.length;
    if (room <= 0) continue;
    for (const c of crates) {
      if (c.h.state.kind !== 'chest') continue;
      const inv = c.h.state.inventory;
      const item = (Object.keys(inv) as Item[]).find((it) => canProcess(s.kind, it));
      if (item) return { from: c.i, to: i, item, qty: Math.min(room, HAUL_BATCH, count(inv, item)) };
    }
  }
  return null;
}

/** Carry out a job on the holders' states (returns the two changed states). */
export function applyHaul(from: PieceState, to: PieceState, job: HaulJob): { from: PieceState; to: PieceState } {
  const take = (inv: Inventory) => pay(inv, { [job.item]: job.qty });
  let nextFrom: PieceState;
  if (from.kind === 'drill') nextFrom = { ...from, hopper: take(from.hopper) };
  else if (from.kind === 'fabqueue') nextFrom = { ...from, output: take(from.output) };
  else if (from.kind === 'chest') nextFrom = { ...from, inventory: take(from.inventory) };
  else if (isProcessor(from)) nextFrom = { ...from, output: take(from.output) };
  else throw new Error(`A hauler can't take from a ${from.kind}`);
  let nextTo: PieceState;
  if (to.kind === 'chest') nextTo = { ...to, inventory: add(to.inventory, job.item, job.qty) };
  else if (isProcessor(to)) nextTo = { ...to, queue: [...to.queue, ...Array<Item>(job.qty).fill(job.item)] };
  else throw new Error(`A hauler can't deliver to a ${to.kind}`);
  return { from: nextFrom, to: nextTo };
}
