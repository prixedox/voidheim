// Tonics: fermented drinks with an instant heal or a timed status. Pure.
import type { Item } from './items';
import { applyTimed, type Timed, type TimedStatus } from './status';

export interface TonicDef {
  heal?: number;
  status?: [TimedStatus, number];
  /** Also clears this status (antitox cures poison). */
  cures?: TimedStatus;
}

export const TONICS: Partial<Record<Item, TonicDef>> = {
  healing_tonic: { heal: 50 },
  greater_tonic: { heal: 100 },
  vigor_tonic: { status: ['vigor', 300] },
  frost_ward: { status: ['frost_ward', 600] },
  antitox: { status: ['antitox', 300], cures: 'poisoned' },
  burden_tonic: { status: ['unburdened', 600] },
};

/** Seconds before the same tonic can be drunk again (Valheim's mead cooldown). */
export const TONIC_COOLDOWN = 60;

export const UNBURDENED_CARRY = 150;

export function isTonic(item: Item): boolean {
  return item in TONICS;
}

/** The statuses after drinking `item`, and how much it heals. */
export function drink(item: Item, timed: Timed): { timed: Timed; heal: number } {
  const t = TONICS[item];
  if (!t) throw new Error(`${item} is not a tonic`);
  let next = timed;
  if (t.cures) {
    const { [t.cures]: _gone, ...rest } = next;
    next = rest;
  }
  if (t.status) next = applyTimed(next, t.status[0], t.status[1]);
  return { timed: next, heal: t.heal ?? 0 };
}
