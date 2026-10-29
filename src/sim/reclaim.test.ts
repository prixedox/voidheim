import { describe, expect, it } from 'vitest';
import {
  HELD_O2_DRAIN, heldShare, isHeld, podArea, POD_HELD_RADIUS, RECLAIM_DECAY, RECLAIM_GROWTH, RECLAIM_MAX_RADIUS, spawnCap, stepReclaimer,
  WILD_DISTANCE, wildness, type ReclaimerState,
} from './reclaim';
import { rollStars } from './creatures';
import { calmInput, newVitals, stepVitals } from './vitals';
import { parseSave, SAVE_VERSION } from './save';
import good from './save.test.fixture';

const DAY = 360;

describe('reclaimers', () => {
  it('grow a day\'s worth while working, stop at the cap, and fall back without power', () => {
    let s: ReclaimerState = { kind: 'reclaimer', radius: 0 };
    for (let t = 0; t < DAY; t++) s = stepReclaimer(s, 1, true, DAY);
    expect(s.radius).toBeCloseTo(RECLAIM_GROWTH);
    for (let t = 0; t < DAY * 5; t++) s = stepReclaimer(s, 1, true, DAY);
    expect(s.radius).toBe(RECLAIM_MAX_RADIUS);
    for (let t = 0; t < DAY; t++) s = stepReclaimer(s, 1, false, DAY);
    expect(s.radius).toBeCloseTo(RECLAIM_MAX_RADIUS - RECLAIM_DECAY);
    const empty = { kind: 'reclaimer' as const, radius: 0 };
    expect(stepReclaimer(empty, 10, false, DAY)).toBe(empty);
  });
});

describe('held ground', () => {
  const areas = [podArea(), { x: 200, z: 0, r: 40 }];

  it('is held inside any area, and wildness rises with the distance past its edge', () => {
    expect(isHeld(areas, 0, POD_HELD_RADIUS - 1)).toBe(true);
    expect(isHeld(areas, 230, 0)).toBe(true);
    expect(isHeld(areas, 100, 0)).toBe(false);
    expect(wildness(areas, 230, 0)).toBe(0);
    expect(wildness(areas, 0, -(POD_HELD_RADIUS + WILD_DISTANCE / 2))).toBeCloseTo(0.5);
    expect(wildness(areas, 0, -400)).toBe(1);
  });

  it('measures the share of the moon held', () => {
    const pod = heldShare([podArea()], 420);
    expect(pod).toBeGreaterThan(0.003);
    expect(pod).toBeLessThan(0.008);
    expect(heldShare(areas, 420)).toBeGreaterThan(pod);
  });

  it('halves outdoor oxygen drain', () => {
    const v = newVitals(100);
    const wild = stepVitals(v, calmInput(10, false, false));
    const held = stepVitals(v, { ...calmInput(10, false, false), o2DrainMult: HELD_O2_DRAIN });
    expect(100 - held.oxygen).toBeCloseTo((100 - wild.oxygen) * HELD_O2_DRAIN);
  });

  it('thins spawns near held ground and makes stars rarer there', () => {
    expect(spawnCap(6, 0)).toBe(3);
    expect(spawnCap(6, 1)).toBe(6);
    expect(spawnCap(1, 0)).toBe(1);
    const stars = (wild: number) => {
      let r = 0;
      const rand = () => (r = (r + 0.618034) % 1);
      let n = 0;
      for (let i = 0; i < 1000; i++) n += rollStars(rand, false, wild);
      return n;
    };
    expect(stars(1)).toBeGreaterThan(stars(0) * 3);
  });
});

describe('save v8', () => {
  it('lands a v7 world on a new one, carrying research and refunding the base with its contents', () => {
    const v7 = { ...good, version: 7 };
    const s = parseSave(JSON.stringify(v7));
    expect(s.version).toBe(SAVE_VERSION);
    expect(s.seed).not.toBe(good.seed);
    expect(s.pieces).toEqual([]);
    expect(s.progress.research).toEqual(good.progress.research);
    const crate = s.caches[0].inventory;
    // The chest's biomass and the sled's cargo come back with the pieces' own costs.
    expect(crate.biomass).toBeGreaterThanOrEqual(9);
    expect(crate.ferrite).toBeGreaterThanOrEqual(30);
  });

  it('reads a reclaimer\'s held radius, within its cap', () => {
    const withReclaimer = (radius: number) => JSON.stringify({ ...good, pieces: [{ kind: 'reclaimer', x: 0, z: 0, rot: 0, hp: 200, y: 0, state: { kind: 'reclaimer', radius } }] });
    expect(parseSave(withReclaimer(33)).pieces[0].state).toEqual({ kind: 'reclaimer', radius: 33 });
    expect(() => parseSave(withReclaimer(RECLAIM_MAX_RADIUS + 1))).toThrow(/radius/);
  });
});
