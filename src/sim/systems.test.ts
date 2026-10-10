import { describe, expect, it } from 'vitest';
import { eat, foodBonus, stepFoods, FOODS } from './food';
import { incomingDamage } from './combat';
import { dropOnDeath, recoverCache } from './death';
import { bordersCell, damagePiece, pieceHalfExtents, rampHeightAt, samePlacement, snapPiece, WALL_HEIGHT } from './build';
import { decodeExplored, encodeExplored, EXPLORE_SIZE, isExplored, markExplored, newExplored } from './explore';
import { DEFAULT_SETTINGS, parseSettings } from './settings';
import { newProgress } from './items';

describe('food', () => {
  it('holds two distinct foods and refuses a third', () => {
    let r = eat([], 'ration');
    if (!r.ok) throw new Error(r.reason);
    r = eat(r.foods, 'stim_gel');
    if (!r.ok) throw new Error(r.reason);
    expect(r.foods.map((f) => f.item)).toEqual(['ration', 'stim_gel']);
    expect(eat(r.foods, 'spore_cake')).toEqual({ ok: false, reason: 'Stomach full. Wait for a meal to digest.' });
  });

  it('refreshes the same food only when nearly digested', () => {
    const fresh = [{ item: 'ration' as const, remaining: FOODS.ration.duration }];
    expect(eat(fresh, 'ration').ok).toBe(false);
    const late = [{ item: 'ration' as const, remaining: FOODS.ration.duration * 0.2 }];
    const r = eat(late, 'ration');
    expect(r.ok && r.foods[0].remaining).toBe(FOODS.ration.duration);
  });

  it('bonus fades linearly and expired food is removed', () => {
    const full = [{ item: 'spore_cake' as const, remaining: FOODS.spore_cake.duration }];
    expect(foodBonus(full)).toEqual({ health: 45, stamina: 25 });
    const half = stepFoods(full, FOODS.spore_cake.duration / 2);
    expect(foodBonus(half).health).toBeCloseTo(22.5);
    expect(stepFoods(full, FOODS.spore_cake.duration + 1)).toEqual([]);
  });
});

describe('combat', () => {
  it('dodge negates, block reduces, empty-stamina block breaks guard', () => {
    expect(incomingDamage(20, { blocking: true, dodging: true, stamina: 0 })).toEqual({ damage: 0, staminaCost: 0, outcome: 'dodged' });
    expect(incomingDamage(20, { blocking: false, dodging: false, stamina: 100 })).toEqual({ damage: 20, staminaCost: 0, outcome: 'hit' });
    expect(incomingDamage(20, { blocking: true, dodging: false, stamina: 100 })).toEqual({ damage: 5, staminaCost: 16, outcome: 'blocked' });
    expect(incomingDamage(20, { blocking: true, dodging: false, stamina: 10 })).toEqual({ damage: 20, staminaCost: 10, outcome: 'guard_break' });
  });
});

describe('death caches', () => {
  const carrying = { ...newProgress(), inventory: { ferrite: 3, biomass: 2 } };

  it('drops all items but keeps tools', () => {
    const r = dropOnDeath(carrying, [], { x: 10, z: 20 }, 1);
    expect(r.progress.inventory).toEqual({});
    expect(r.progress.tools).toEqual(carrying.tools);
    expect(r.caches).toEqual([{ id: 1, x: 10, z: 20, inventory: { ferrite: 3, biomass: 2 } }]);
  });

  it('dying empty-handed makes no cache', () => {
    expect(dropOnDeath({ ...newProgress(), inventory: { ferrite: 0 } }, [], { x: 0, z: 0 }, 1).caches).toEqual([]);
  });

  it('a second death keeps the first cache; recovering merges only that one', () => {
    const first = dropOnDeath(carrying, [], { x: 10, z: 20 }, 1);
    const regathered = { ...first.progress, inventory: { ferrite: 1 } };
    const second = dropOnDeath(regathered, first.caches, { x: 50, z: 50 }, 2);
    expect(second.caches.map((c) => c.id)).toEqual([1, 2]);
    const back = recoverCache({ ...second.progress, inventory: { regolith: 1 } }, second.caches, 1);
    expect(back.progress.inventory).toEqual({ regolith: 1, ferrite: 3, biomass: 2 });
    expect(back.caches.map((c) => c.id)).toEqual([2]);
    expect(() => recoverCache(back.progress, back.caches, 1)).toThrow(/no cache with id 1/);
  });
});

describe('building v2', () => {
  it('doors snap like walls; ramps like floors', () => {
    expect(snapPiece('door', 2.7, 1.2, 1)).toEqual({ kind: 'door', x: 2, z: 1, rot: 1 });
    expect(snapPiece('ramp', 2.7, -0.4, 3)).toEqual({ kind: 'ramp', x: 3, z: -1, rot: 3 });
  });

  it('a door and a wall cannot share an edge; a floor and a ramp cannot share a cell; a machine may sit on a floor', () => {
    expect(samePlacement({ kind: 'wall', x: 1, z: 2, rot: 0 }, { kind: 'door', x: 1, z: 2, rot: 2 })).toBe(true);
    expect(samePlacement({ kind: 'floor', x: 1, z: 1, rot: 0 }, { kind: 'ramp', x: 1, z: 1, rot: 3 })).toBe(true);
    expect(samePlacement({ kind: 'floor', x: 1, z: 1, rot: 0 }, { kind: 'generator', x: 1, z: 1, rot: 0 })).toBe(false);
    expect(samePlacement({ kind: 'generator', x: 1, z: 1, rot: 0 }, { kind: 'fabricator', x: 1, z: 1, rot: 0 })).toBe(true);
  });

  it('ramps climb one wall height across the cell in their facing direction', () => {
    const at = (rot: number, x: number, z: number) => rampHeightAt({ kind: 'ramp', x: 1, z: 1, rot }, 0, x, z);
    // rot 0 climbs toward +z
    expect(at(0, 1, 0)).toBeCloseTo(0);
    expect(at(0, 1, 1)).toBeCloseTo(WALL_HEIGHT / 2);
    expect(at(0, 1, 2)).toBeCloseTo(WALL_HEIGHT);
    // rot 1 climbs toward +x, rot 2 toward -z, rot 3 toward -x
    expect(at(1, 2, 1)).toBeCloseTo(WALL_HEIGHT);
    expect(at(2, 1, 0)).toBeCloseTo(WALL_HEIGHT);
    expect(at(3, 0, 1)).toBeCloseTo(WALL_HEIGHT);
    expect(at(0, 3.5, 1)).toBeNull();
  });

  it('knows which walls border a cell', () => {
    expect(bordersCell({ kind: 'wall', x: 1, z: 2, rot: 0 }, 1, 1)).toBe(true);
    expect(bordersCell({ kind: 'wall', x: 1, z: 0, rot: 2 }, 1, 1)).toBe(true);
    expect(bordersCell({ kind: 'door', x: 2, z: 1, rot: 1 }, 1, 1)).toBe(true);
    expect(bordersCell({ kind: 'wall', x: 3, z: 2, rot: 0 }, 1, 1)).toBe(false);
    expect(bordersCell({ kind: 'floor', x: 1, z: 1, rot: 0 }, 1, 1)).toBe(false);
  });

  it('ramps are walkable; damage floors at zero', () => {
    expect(pieceHalfExtents({ kind: 'ramp', x: 1, z: 1, rot: 0 })).toBeNull();
    expect(pieceHalfExtents({ kind: 'door', x: 1, z: 2, rot: 0 })).toEqual({ hx: 1, hz: 0.15 });
    expect(damagePiece(10, 25)).toBe(0);
    expect(damagePiece(100, 25)).toBe(75);
  });
});

describe('explore', () => {
  it('reveals a disc around the player and ignores the world edge', () => {
    const g = newExplored();
    expect(markExplored(g, 0, 0, 20)).toBe(true);
    const mid = EXPLORE_SIZE / 2;
    expect(isExplored(g, mid, mid)).toBe(true);
    expect(isExplored(g, mid + 4, mid)).toBe(false);
    expect(markExplored(g, 0, 0, 20)).toBe(false);
    expect(markExplored(g, 9999, 9999, 20)).toBe(false);
    expect(() => markExplored(g, -240, -240, 30)).not.toThrow();
    expect(isExplored(g, 0, 0)).toBe(true);
  });

  it('round-trips and rejects junk', () => {
    const g = newExplored();
    markExplored(g, 100, -50, 40);
    expect(decodeExplored(encodeExplored(g))).toEqual(g);
    expect(decodeExplored('')).toEqual(newExplored());
    expect(() => decodeExplored('%%%')).toThrow(/base64/);
    expect(() => decodeExplored(btoa('short'))).toThrow(/cells/);
  });
});

describe('settings', () => {
  it('defaults when missing or corrupt, clamps out-of-range, fills partial', () => {
    expect(parseSettings(null)).toEqual({ settings: DEFAULT_SETTINGS, error: null });
    const junk = parseSettings('{oops');
    expect(junk.settings).toEqual(DEFAULT_SETTINGS);
    expect(junk.error).toMatch(/not valid JSON/);
    expect(parseSettings('[1]').error).toMatch(/not an object/);
    expect(parseSettings('{"sensitivity": 50, "fov": 10}').settings).toEqual({ ...DEFAULT_SETTINGS, sensitivity: 3, fov: 50 });
    expect(parseSettings('{"invertY": true}').settings).toEqual({ ...DEFAULT_SETTINGS, invertY: true });
  });
});
