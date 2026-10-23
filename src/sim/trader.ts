// The salvager trader: buys treasures for data chips and sells what you can't make. Pure.
import { add, count, type Inventory, type Item } from './items';

export interface Offer {
  item: Item;
  qty: number;
  /** Data chips. */
  price: number;
}

export const CURRENCY: Item = 'data_chip';

export const SHOP: Offer[] = [
  { item: 'grav_coil', qty: 1, price: 120 },
  { item: 'sunroot', qty: 5, price: 8 },
  { item: 'violet_bean', qty: 5, price: 12 },
  { item: 'bog_rice', qty: 5, price: 12 },
  { item: 'frostcap', qty: 3, price: 20 },
  { item: 'ember_pepper', qty: 3, price: 25 },
  { item: 'medkit', qty: 3, price: 12 },
  { item: 'o2_canister', qty: 1, price: 15 },
  { item: 'ironite_bolt', qty: 20, price: 15 },
];

/** The orbital station's trader carries the salvager's stock plus spacefaring goods. */
export const ORBIT_SHOP: Offer[] = [
  ...SHOP,
  { item: 'fuel_cell', qty: 2, price: 10 },
  { item: 'crystal', qty: 3, price: 45 },
  { item: 'argentite', qty: 2, price: 40 },
];

/** Survey data the station's uplink gives per data chip. */
export const UPLINK_DATA_PER_CHIP = 6;

/** What the trader pays per unit. */
export const BUYS: Partial<Record<Item, number>> = { relic: 15, void_pearl: 40 };

export type TradeResult = { ok: true; inventory: Inventory } | { ok: false; reason: string };

export function buy(inv: Inventory, offer: Offer): TradeResult {
  const have = count(inv, CURRENCY);
  if (have < offer.price) return { ok: false, reason: `Need ${offer.price} data chips (you have ${have}).` };
  const next = { ...inv, [CURRENCY]: have - offer.price };
  if (next[CURRENCY] === 0) delete next[CURRENCY];
  return { ok: true, inventory: add(next, offer.item, offer.qty) };
}

/** Sell every unit of `item` you carry. */
export function sell(inv: Inventory, item: Item): TradeResult {
  const price = BUYS[item];
  if (price === undefined) return { ok: false, reason: 'The salvager has no use for that.' };
  const n = count(inv, item);
  if (n === 0) return { ok: false, reason: 'You have none to sell.' };
  const next = { ...inv };
  delete next[item];
  return { ok: true, inventory: add(next, CURRENCY, n * price) };
}
