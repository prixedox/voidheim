import { describe, expect, it } from 'vitest';
import { terrainHeight, hivePosition, zoneAt, WASTES_RADIUS } from './terrain';
import { add, canAfford, craft, newProgress, pay, refund, MAX_O2_TANKS, type Progress } from './items';
import { newVitals, spendStamina, stepVitals } from './vitals';
import { snapPiece, samePlacement } from './build';
import { parseSave, SAVE_VERSION, type SaveData } from './save';

describe('terrain', () => {
  it('is deterministic per seed and differs across seeds', () => {
    expect(terrainHeight(1, 50.5, -30.2)).toBe(terrainHeight(1, 50.5, -30.2));
    expect(terrainHeight(1, 50.5, -30.2)).not.toBe(terrainHeight(2, 50.5, -30.2));
  });

  it('flattens the crash site and stays in sane bounds', () => {
    expect(terrainHeight(42, 0, 0)).toBeCloseTo(0);
    expect(terrainHeight(42, 5, 5)).toBeCloseTo(0);
    for (let i = 0; i < 2000; i++) {
      const h = terrainHeight(42, (i * 37) % 480 - 240, (i * 91) % 480 - 240);
      expect(Math.abs(h)).toBeLessThan(25);
    }
  });

  it('places the hive in the wastes', () => {
    const h = hivePosition(42);
    expect(zoneAt(h.x, h.z)).toBe('wastes');
    expect(Math.hypot(h.x, h.z)).toBeGreaterThan(WASTES_RADIUS);
  });
});

describe('inventory', () => {
  it('adds, pays and refunds without mutating input', () => {
    const inv = add({}, 'regolith', 5);
    expect(canAfford(inv, { regolith: 5 })).toBe(true);
    expect(canAfford(inv, { regolith: 6 })).toBe(false);
    const paid = pay(inv, { regolith: 3 });
    expect(paid.regolith).toBe(2);
    expect(inv.regolith).toBe(5);
    expect(refund(paid, { regolith: 3, biomass: 1 })).toEqual({ regolith: 5, biomass: 1 });
  });

  it('refuses to pay what it cannot afford', () => {
    expect(() => pay({}, { ferrite: 1 })).toThrow(/cannot afford 1 Ferrite/);
  });
});

describe('crafting', () => {
  const rich = (): Progress => ({
    ...newProgress(),
    inventory: { regolith: 50, biomass: 50, ferrite: 50, chitin: 50, crystal: 50 },
  });

  it('crafts a tool, equips it, and charges the cost', () => {
    const r = craft(rich(), 'ferrite_drill');
    expect(r.ok).toBe(true);
    if (!r.ok) return;
    expect(r.progress.tools).toContain('ferrite_drill');
    expect(r.progress.equipped).toBe('ferrite_drill');
    expect(r.progress.inventory.regolith).toBe(40);
  });

  it('rejects duplicates, unaffordable recipes and unknown ids', () => {
    expect(craft(newProgress(), 'ferrite_drill')).toEqual({ ok: false, reason: 'Need 10 Regolith, 6 Biomass' });
    const owned = craft(rich(), 'ferrite_drill');
    if (!owned.ok) throw new Error('setup failed');
    expect(craft(owned.progress, 'ferrite_drill').ok).toBe(false);
    expect(craft(rich(), 'nope').ok).toBe(false);
  });

  it('caps O2 tanks', () => {
    let p = rich();
    for (let i = 0; i < MAX_O2_TANKS; i++) {
      const r = craft(p, 'o2tank');
      if (!r.ok) throw new Error(r.reason);
      p = r.progress;
    }
    expect(p.o2Tanks).toBe(MAX_O2_TANKS);
    expect(craft(p, 'o2tank').ok).toBe(false);
  });
});

describe('vitals', () => {
  it('drains oxygen outside, refills inside, suffocates at zero', () => {
    const v = newVitals(100);
    const out = stepVitals(v, { dt: 10, breathable: false, sprinting: false });
    expect(out.oxygen).toBeLessThan(100);
    expect(stepVitals(out, { dt: 10, breathable: true, sprinting: false }).oxygen).toBe(100);
    const empty = { ...v, oxygen: 0 };
    expect(stepVitals(empty, { dt: 2, breathable: false, sprinting: false }).health).toBe(90);
  });

  it('sprinting drains stamina and oxygen faster', () => {
    const v = newVitals(100);
    const walk = stepVitals(v, { dt: 1, breathable: false, sprinting: false });
    const run = stepVitals(v, { dt: 1, breathable: false, sprinting: true });
    expect(run.oxygen).toBeLessThan(walk.oxygen);
    expect(run.stamina).toBeLessThan(walk.stamina);
  });

  it('spendStamina returns null when exhausted', () => {
    expect(spendStamina({ ...newVitals(100), stamina: 3 }, 5)).toBeNull();
    expect(spendStamina(newVitals(100), 5)?.stamina).toBe(95);
  });
});

describe('building', () => {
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

describe('save', () => {
  const good: SaveData = {
    version: SAVE_VERSION,
    seed: 7,
    player: { x: 1, z: 2 },
    progress: { inventory: { regolith: 3 }, tools: ['multitool'], equipped: 'multitool', o2Tanks: 1 },
    pieces: [{ kind: 'wall', x: 1, z: 2, rot: 1 }],
    time: 100,
    queenDefeated: false,
  };

  it('round-trips', () => {
    expect(parseSave(JSON.stringify(good))).toEqual(good);
  });

  it('rejects tampered data with a pointed message', () => {
    const bad = (patch: object) => JSON.stringify({ ...good, ...patch });
    expect(() => parseSave(bad({ version: 99 }))).toThrow(/version/);
    expect(() => parseSave(bad({ pieces: [{ kind: 'castle', x: 0, z: 0, rot: 0 }] }))).toThrow(/pieces\[0\]\.kind/);
    expect(() =>
      parseSave(bad({ progress: { ...good.progress, inventory: { gold: 5 } } })),
    ).toThrow(/inventory\.gold/);
    expect(() =>
      parseSave(bad({ progress: { ...good.progress, equipped: 'crystal_lance' } })),
    ).toThrow(/equipped/);
  });
});
