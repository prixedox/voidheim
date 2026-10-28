// Space events: meteor showers, solar flares, ion storms, hunters' nights and swarms. Each day's event is
// fixed by the world seed, so ORRA can forecast it a day ahead and nothing needs saving. Pure.
import type { PieceKind } from './build';

export type EventKind = 'meteors' | 'flare' | 'ion' | 'hunters' | 'swarm';

export interface EventDef {
  name: string;
  /** Start and end as fractions of the day (0 = midnight). */
  window: [number, number];
  /** ORRA's forecast the day before. */
  forecast: string;
  /** Said when it starts. */
  onset: string;
}

export const EVENTS: Record<EventKind, EventDef> = {
  meteors: {
    name: 'Meteor shower', window: [0.36, 0.44],
    forecast: 'Debris field crossing our orbit tomorrow morning: meteors. Stay clear of impacts; the craters will hold ore.',
    onset: 'Meteors incoming! Impacts burn anything beneath them. Mine the craters afterwards.',
  },
  flare: {
    name: 'Solar flare', window: [0.5, 0.55],
    forecast: 'The sun is building to a flare: tomorrow at noon. Get under shielding or underground.',
    onset: 'Solar flare! Radiation outside a shielded habitat or a dungeon.',
  },
  ion: {
    name: 'Ion storm', window: [0.62, 0.7],
    forecast: 'Ion storm forming for tomorrow afternoon. Machines, turrets, pads and suit modules will go dark.',
    onset: 'Ion storm! Electronics are down: base power, turrets, teleport pads, jetpack, grapple and visor.',
  },
  hunters: {
    name: 'Hunters\' night', window: [0.78, 1],
    forecast: 'Both moons go dark tomorrow night: the lumen hunters will be out. Their glands are worth a lot of data.',
    onset: 'The moons are dark. Lumen hunters are out tonight.',
  },
  swarm: {
    name: 'Swarm', window: [0.82, 1],
    forecast: 'Seismic chatter: tomorrow night a swarm will home in on your noisiest base.',
    onset: 'The swarm is here, drawn by the noise of your machines.',
  },
};

/** Quiet first days, then roughly every other day something happens. */
const GRACE_DAYS = 2;
const WEIGHTS: [EventKind | null, number][] = [[null, 45], ['meteors', 15], ['flare', 10], ['ion', 10], ['hunters', 8], ['swarm', 12]];

function hash(seed: number, day: number): number {
  let h = Math.imul(seed ^ 0x2545f491, 0x9e3779b1) ^ Math.imul(day + 1, 0x85ebca6b);
  h = Math.imul(h ^ (h >>> 15), 0xc2b2ae35);
  return ((h ^ (h >>> 13)) >>> 0) / 4294967296;
}

/** The event planned for `day` (0-based), or null for a quiet day. */
export function eventFor(seed: number, day: number): EventKind | null {
  if (day < GRACE_DAYS) return null;
  const total = WEIGHTS.reduce((s, [, w]) => s + w, 0);
  let roll = hash(seed, day) * total;
  for (const [kind, w] of WEIGHTS) {
    roll -= w;
    if (roll < 0) return kind;
  }
  return null;
}

/** 0 before the window, 1 after, and how far through it in between; null outside. */
export function eventProgress(kind: EventKind, dayPhase: number): number | null {
  const [a, b] = EVENTS[kind].window;
  return dayPhase >= a && dayPhase < b ? (dayPhase - a) / (b - a) : null;
}

/** How loud each machine is: what draws a swarm. */
export const NOISE: Partial<Record<PieceKind, number>> = {
  smelter: 3, kiln: 2, blast_furnace: 4, drill: 3, biomass_burner: 2, generator: 1, fermenter: 1, turret: 1, forge: 2, reclaimer: 2,
};
/** A base this loud draws a swarm on a swarm night. */
export const SWARM_NOISE = 5;
/** Only while you're this close to it. */
export const SWARM_RANGE = 150;

export function noiseOf(pieces: PieceKind[]): number {
  return pieces.reduce((s, k) => s + (NOISE[k] ?? 0), 0);
}

/** Ore-bearing meteorites one shower drops near you. */
export const METEORS_PER_SHOWER = 6;
export const METEORITE_HP = 90;
