// Held ground: a Reclaimer that is powered, on a network with a pressurised habitat, reclaims the land
// around it a little more each day, and loses it again without power. The crash pod always holds a patch.
// Held ground has no wild spawns and thinner danger; how far you stand from it is the wildness that sets
// how strong creatures are. Pure.

export interface ReclaimerState {
  kind: 'reclaimer';
  /** Metres of held ground around it. */
  radius: number;
}

export const RECLAIM_MAX_RADIUS = 60;
/** Metres gained per game day while working, and lost per day while not. */
export const RECLAIM_GROWTH = 24;
export const RECLAIM_DECAY = 12;
/** The crash pod's patch never grows or fades. */
export const POD_HELD_RADIUS = 30;
/** Wildness reaches its full value this far from held ground. */
export const WILD_DISTANCE = 220;
/** Outdoors on held ground, oxygen drains at this share of the usual rate. */
export const HELD_O2_DRAIN = 0.5;

export function stepReclaimer(s: ReclaimerState, dt: number, working: boolean, dayLength: number): ReclaimerState {
  const rate = (working ? RECLAIM_GROWTH : -RECLAIM_DECAY) / dayLength;
  const radius = Math.min(RECLAIM_MAX_RADIUS, Math.max(0, s.radius + rate * dt));
  return radius === s.radius ? s : { kind: 'reclaimer', radius };
}

export interface HeldArea {
  x: number;
  z: number;
  r: number;
}

export function podArea(): HeldArea {
  return { x: 0, z: 0, r: POD_HELD_RADIUS };
}

export function isHeld(areas: HeldArea[], x: number, z: number): boolean {
  return areas.some((a) => Math.hypot(a.x - x, a.z - z) < a.r);
}

/** 0 on held ground, rising to 1 at WILD_DISTANCE beyond the nearest edge of it. */
export function wildness(areas: HeldArea[], x: number, z: number): number {
  let gap = Infinity;
  for (const a of areas) gap = Math.min(gap, Math.hypot(a.x - x, a.z - z) - a.r);
  return Math.min(1, Math.max(0, gap / WILD_DISTANCE));
}

/** Share of the moon (inside the void storm, `radius` metres) that is held, sampled on a grid of about 84². */
export function heldShare(areas: HeldArea[], radius: number): number {
  let total = 0;
  let held = 0;
  const step = radius / 42;
  for (let x = -radius; x <= radius; x += step) {
    for (let z = -radius; z <= radius; z += step) {
      if (Math.hypot(x, z) > radius) continue;
      total++;
      if (isHeld(areas, x, z)) held++;
    }
  }
  return held / total;
}

/** Wild creatures near held ground come in smaller numbers: half the cap at its edge, the full cap far out. */
export function spawnCap(cap: number, wild: number): number {
  return Math.max(1, Math.round(cap * (0.5 + 0.5 * wild)));
}
