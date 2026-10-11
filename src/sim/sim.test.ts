import { describe, expect, it } from 'vitest';
import { biomeAt, terrainHeight, WORLD_HALF } from './terrain';
import { lairPosition } from './bosses';
import { add, blocksTeleport, canAfford, inventoryWeight, pay, refund } from './items';
import { calmInput, newVitals, spendStamina, stepVitals } from './vitals';
import { snapPiece, samePlacement } from './build';

describe('terrain', () => {
  it('is deterministic per seed and differs across seeds', () => {
    expect(terrainHeight(1, 50.5, -30.2)).toBe(terrainHeight(1, 50.5, -30.2));
    expect(terrainHeight(1, 50.5, -30.2)).not.toBe(terrainHeight(2, 50.5, -30.2));
  });

  it('flattens the crash site and stays in sane bounds', () => {
    expect(terrainHeight(42, 0, 0)).toBeCloseTo(0);
    expect(terrainHeight(42, 5, 5)).toBeCloseTo(0);
    for (let i = 0; i < 4000; i++) {
      const h = terrainHeight(42, ((i * 37) % (2 * WORLD_HALF)) - WORLD_HALF, ((i * 91) % (2 * WORLD_HALF)) - WORLD_HALF);
      expect(h).toBeGreaterThan(-30);
      expect(h).toBeLessThan(90);
    }
  });

  it('starts in the plains and puts the queen far from the mother', () => {
    expect(biomeAt(42, 0, 0)).toBe('plains');
    for (const seed of [1, 42, 999, 123456]) {
      const m = lairPosition(seed, 'brood_mother');
      const q = lairPosition(seed, 'queen');
      expect(Math.hypot(m.x - q.x, m.z - q.z)).toBeGreaterThan(150);
      expect(lairPosition(seed, 'queen')).toEqual(q);
    }
  });
});

describe('inventory', () => {
  it('adds, pays and refunds without mutating input; paying to zero drops the line', () => {
    const inv = add({}, 'regolith', 5);
    expect(canAfford(inv, { regolith: 5 })).toBe(true);
    expect(canAfford(inv, { regolith: 6 })).toBe(false);
    const paid = pay(inv, { regolith: 3 });
    expect(paid.regolith).toBe(2);
    expect(inv.regolith).toBe(5);
    expect(refund(paid, { regolith: 3, biomass: 1 })).toEqual({ regolith: 5, biomass: 1 });
    expect(pay(inv, { regolith: 5 })).toEqual({});
  });

  it('refuses to pay what it cannot afford', () => {
    expect(() => pay({}, { ferrite: 1 })).toThrow(/cannot afford 1 Ferrite Ore/);
  });

  it('weighs items and knows what blocks portals', () => {
    expect(inventoryWeight({ regolith: 10, biomass: 4 })).toBe(12);
    expect(blocksTeleport({ regolith: 10, ferrite: 1, duralloy: 2 })).toEqual(['ferrite', 'duralloy']);
  });
});

describe('vitals', () => {
  it('drains oxygen outside, refills inside, suffocates at zero', () => {
    const v = newVitals(100);
    const out = stepVitals(v, calmInput(10, false, false));
    expect(out.oxygen).toBeLessThan(100);
    expect(stepVitals(out, calmInput(10, true, false)).oxygen).toBe(100);
    const empty = { ...v, oxygen: 0 };
    expect(stepVitals(empty, calmInput(2, false, false)).health).toBe(90);
  });

  it('sprinting drains stamina and oxygen faster', () => {
    const v = newVitals(100);
    const walk = stepVitals(v, calmInput(1, false, false));
    const run = stepVitals(v, calmInput(1, false, true));
    expect(run.oxygen).toBeLessThan(walk.oxygen);
    expect(run.stamina).toBeLessThan(walk.stamina);
  });

  it('statuses: hazards hurt, poison blocks regen, encumbrance drains stamina', () => {
    const v = { ...newVitals(100), health: 50, stamina: 50 };
    expect(stepVitals(v, { ...calmInput(1, false, false), dps: 5 }).health).toBe(45);
    expect(stepVitals(v, { ...calmInput(1, true, false), healthRegenAllowed: false }).health).toBe(50);
    expect(stepVitals(v, { ...calmInput(1, false, false), encumbered: true }).stamina).toBeLessThan(50);
  });

  it('spendStamina returns null when exhausted', () => {
    expect(spendStamina({ ...newVitals(100), stamina: 3 }, 5)).toBeNull();
    expect(spendStamina(newVitals(100), 5)?.stamina).toBe(95);
  });
});

describe('building snap', () => {
  it('snaps floors to cell centres and walls to cell edges', () => {
    expect(snapPiece('floor', 2.7, -0.4, 0)).toEqual({ kind: 'floor', x: 3, z: -1, rot: 0 });
    expect(snapPiece('wall', 2.7, 1.2, 0)).toEqual({ kind: 'wall', x: 3, z: 2, rot: 0 });
    expect(snapPiece('wall', 2.7, 1.2, 1)).toEqual({ kind: 'wall', x: 2, z: 1, rot: 1 });
    expect(snapPiece('wall', 0, 0, -1).rot).toBe(3);
  });

  it('treats opposite wall rotations as the same placement', () => {
    expect(samePlacement({ kind: 'wall', x: 1, z: 2, rot: 0 }, { kind: 'wall', x: 1, z: 2, rot: 2 })).toBe(true);
    expect(samePlacement({ kind: 'wall', x: 1, z: 2, rot: 0 }, { kind: 'wall', x: 1, z: 2, rot: 1 })).toBe(false);
  });
});
