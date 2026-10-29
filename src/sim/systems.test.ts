import { describe, expect, it } from 'vitest';
import { eat, foodBonus, stepFoods, FOODS, type ActiveFood } from './food';
import { applyArmor, incomingDamage, resistedDamage, staggerAmount } from './combat';
import { dropOnDeath, recoverCache } from './death';
import {
  bordersCell, comfortLevel, computeSupport, damagePiece, MIN_SUPPORT, pieceHalfExtents, ROOF_RISE, samePlacement, slopeHeightAt,
  snapPiece, WALL_HEIGHT,
} from './build';
import { decodeExplored, encodeExplored, EXPLORE_SIZE, isExplored, markExplored, newExplored } from './explore';
import { bindable, DEFAULT_BINDINGS, DEFAULT_SETTINGS, parseSettings, rebind } from './settings';
import { WORLD_HALF } from './terrain';
import { addGear, equippedIn, newProgress, type Progress } from './progress';

describe('food', () => {
  it('holds one meal, replaced only once it is nearly digested', () => {
    const none: ActiveFood[] = [];
    const first = eat(none, 'ration');
    if (!first.ok) throw new Error(first.reason);
    expect(first.foods).toEqual([{ item: 'ration', remaining: FOODS.ration.duration }]);
    expect(eat(first.foods, 'spore_cake')).toEqual({ ok: false, reason: 'Still digesting your last meal.' });
    const late = [{ item: 'ration' as const, remaining: FOODS.ration.duration * 0.2 }];
    const r = eat(late, 'spore_cake');
    expect(r.ok && r.foods).toEqual([{ item: 'spore_cake', remaining: FOODS.spore_cake.duration }]);
  });

  it('bonus fades linearly, regen stays, and expired food is removed', () => {
    const full = [{ item: 'spore_cake' as const, remaining: FOODS.spore_cake.duration }];
    expect(foodBonus(full)).toEqual({ health: 40, stamina: 120, regen: 2 });
    const half = stepFoods(full, FOODS.spore_cake.duration / 2);
    expect(foodBonus(half).stamina).toBeCloseTo(60);
    expect(foodBonus(half).regen).toBe(2);
    expect(stepFoods(full, FOODS.spore_cake.duration + 1)).toEqual([]);
  });
});

describe('combat', () => {
  const base = { blocking: false, parrying: false, dodging: false, stamina: 100, blockPower: 20, parryBonus: 2, armor: 0, blockStaminaMult: 1 };

  it('applies the Valheim armor curve', () => {
    expect(applyArmor(40, 10)).toBe(30);
    expect(applyArmor(10, 10)).toBeCloseTo(2.5);
    expect(applyArmor(10, 0)).toBe(10);
  });

  it('dodge negates, block reduces, parry negates, empty-stamina block breaks guard', () => {
    expect(incomingDamage({ slash: 20 }, { ...base, blocking: true, dodging: true })).toEqual({ damage: 0, staminaCost: 0, outcome: 'dodged' });
    expect(incomingDamage({ slash: 20 }, base)).toEqual({ damage: 20, staminaCost: 0, outcome: 'hit' });
    const blocked = incomingDamage({ slash: 20 }, { ...base, blocking: true });
    expect(blocked.outcome).toBe('blocked');
    expect(blocked.damage).toBeCloseTo(5);
    expect(blocked.staminaCost).toBe(20);
    expect(incomingDamage({ slash: 20 }, { ...base, blocking: true, parrying: true }).outcome).toBe('parried');
    expect(incomingDamage({ slash: 60 }, { ...base, blocking: true, parrying: true }).outcome).toBe('blocked');
    expect(incomingDamage({ slash: 20 }, { ...base, blocking: true, stamina: 5 })).toEqual({ damage: 20, staminaCost: 5, outcome: 'guard_break' });
  });

  it('resistances scale each damage type; blunt staggers more than pierce', () => {
    expect(resistedDamage({ slash: 10, blunt: 10 }, { slash: 0.5, blunt: 1.5 })).toBe(20);
    expect(resistedDamage({ toxin: 10 }, { toxin: 0 })).toBe(0);
    expect(staggerAmount({ blunt: 10 })).toBeGreaterThan(staggerAmount({ pierce: 10 }));
  });
});

describe('death caches', () => {
  const carrying = (): Progress => ({ ...newProgress(), inventory: { ferrite: 3, biomass: 2 } });

  it('drops what you carry but keeps what you wear; recovery brings it back', () => {
    const p = addGear(carrying(), 'shard_club');
    const r = dropOnDeath(p, [], { x: 10, z: 20 }, 1);
    expect(r.progress.inventory).toEqual({});
    expect(r.progress.gear.map((g) => g.id)).toEqual(['multitool']);
    expect(equippedIn(r.progress, 'hand')?.id).toBe('multitool');
    expect(r.caches[0].gear.map((g) => g.id)).toEqual(['shard_club']);
    const back = recoverCache(r.progress, r.caches, 1);
    expect(back.progress.inventory).toEqual({ ferrite: 3, biomass: 2 });
    expect(back.progress.gear.map((g) => g.id)).toEqual(['multitool', 'shard_club']);
  });

  it('dying empty-handed makes no cache', () => {
    expect(dropOnDeath({ ...newProgress(), gear: [], equipped: {} }, [], { x: 0, z: 0 }, 1).caches).toEqual([]);
  });

  it('renumbers recovered gear so it never clashes with gear made since', () => {
    const first = dropOnDeath(addGear(carrying(), 'shard_club'), [], { x: 10, z: 20 }, 1);
    const crafted = addGear(first.progress, 'shard_club');
    const back = recoverCache(crafted, first.caches, 1);
    expect(new Set(back.progress.gear.map((g) => g.uid)).size).toBe(back.progress.gear.length);
    expect(() => recoverCache(back.progress, back.caches, 1)).toThrow(/no cache with id 1/);
  });
});

describe('building', () => {
  it('doors snap like walls; ramps and roofs like floors', () => {
    expect(snapPiece('door', 2.7, 1.2, 1)).toEqual({ kind: 'door', x: 2, z: 1, rot: 1 });
    expect(snapPiece('ramp', 2.7, -0.4, 3)).toEqual({ kind: 'ramp', x: 3, z: -1, rot: 3 });
    expect(snapPiece('roof', 2.7, -0.4, 3)).toEqual({ kind: 'roof', x: 3, z: -1, rot: 3 });
  });

  it('slots: door/wall share an edge, floor/ramp a cell, machines one per cell, roofs and pillars their own', () => {
    expect(samePlacement({ kind: 'wall', x: 1, z: 2, rot: 0 }, { kind: 'door', x: 1, z: 2, rot: 2 })).toBe(true);
    expect(samePlacement({ kind: 'floor', x: 1, z: 1, rot: 0 }, { kind: 'ramp', x: 1, z: 1, rot: 3 })).toBe(true);
    expect(samePlacement({ kind: 'floor', x: 1, z: 1, rot: 0 }, { kind: 'generator', x: 1, z: 1, rot: 0 })).toBe(false);
    expect(samePlacement({ kind: 'generator', x: 1, z: 1, rot: 0 }, { kind: 'fabricator', x: 1, z: 1, rot: 0 })).toBe(true);
    expect(samePlacement({ kind: 'floor', x: 1, z: 1, rot: 0 }, { kind: 'roof', x: 1, z: 1, rot: 0 })).toBe(false);
  });

  it('slopes climb across the cell in their facing direction', () => {
    const at = (rot: number, x: number, z: number) => slopeHeightAt({ kind: 'ramp', x: 1, z: 1, rot }, 0, x, z);
    expect(at(0, 1, 0)).toBeCloseTo(0);
    expect(at(0, 1, 1)).toBeCloseTo(WALL_HEIGHT / 2);
    expect(at(0, 1, 2)).toBeCloseTo(WALL_HEIGHT);
    expect(at(1, 2, 1)).toBeCloseTo(WALL_HEIGHT);
    expect(at(2, 1, 0)).toBeCloseTo(WALL_HEIGHT);
    expect(at(3, 0, 1)).toBeCloseTo(WALL_HEIGHT);
    expect(at(0, 3.5, 1)).toBeNull();
    expect(slopeHeightAt({ kind: 'roof', x: 1, z: 1, rot: 0 }, 2, 1, 2)).toBeCloseTo(2 + ROOF_RISE);
  });

  it('knows which walls border a cell', () => {
    expect(bordersCell({ kind: 'wall', x: 1, z: 2, rot: 0 }, 1, 1)).toBe(true);
    expect(bordersCell({ kind: 'wall', x: 1, z: 0, rot: 2 }, 1, 1)).toBe(true);
    expect(bordersCell({ kind: 'door', x: 2, z: 1, rot: 1 }, 1, 1)).toBe(true);
    expect(bordersCell({ kind: 'half_wall', x: 2, z: 1, rot: 1 }, 1, 1)).toBe(true);
    expect(bordersCell({ kind: 'wall', x: 3, z: 2, rot: 0 }, 1, 1)).toBe(false);
    expect(bordersCell({ kind: 'floor', x: 1, z: 1, rot: 0 }, 1, 1)).toBe(false);
  });

  it('surfaces are walkable; damage floors at zero', () => {
    expect(pieceHalfExtents({ kind: 'ramp', x: 1, z: 1, rot: 0 })).toBeNull();
    expect(pieceHalfExtents({ kind: 'door', x: 1, z: 2, rot: 0 })).toEqual({ hx: 1, hz: 0.15 });
    expect(damagePiece(10, 25)).toBe(0);
    expect(damagePiece(100, 25)).toBe(75);
  });

  it('support fades away from the ground and timber carries further than composite', () => {
    const wall = { piece: { kind: 'wall' as const, x: 1, z: 0, rot: 0 }, y: 0, grounded: true };
    const floors = [1, 3, 5, 7, 9, 11].map((z) => ({ piece: { kind: 'floor' as const, x: 1, z, rot: 0 }, y: WALL_HEIGHT, grounded: false }));
    const s = computeSupport([wall, ...floors]);
    expect(s[0]).toBe(1);
    expect(s[1]).toBeCloseTo(0.95);
    for (let i = 2; i < s.length; i++) expect(s[i]).toBeLessThan(s[i - 1]);
    expect(s[s.length - 1]).toBeLessThan(MIN_SUPPORT);
    const lone = computeSupport([{ piece: { kind: 'floor', x: 1, z: 1, rot: 0 }, y: 10, grounded: false }]);
    expect(lone[0]).toBe(0);
  });

  it('comfort counts distinct comfort categories among the pieces given', () => {
    const pcs = [
      { kind: 'heater' as const, x: 0, z: 0, rot: 0 },
      { kind: 'heater' as const, x: 2, z: 0, rot: 0 },
      { kind: 'bed' as const, x: 4, z: 0, rot: 0 },
    ];
    expect(comfortLevel(pcs)).toBe(3);
  });
});

describe('explore', () => {
  it('reveals a disc around the player and ignores the world edge', () => {
    const g = newExplored();
    expect(markExplored(g, 0, 0, 20)).toBe(true);
    const mid = Math.floor(EXPLORE_SIZE / 2);
    expect(isExplored(g, mid, mid)).toBe(true);
    expect(isExplored(g, mid + 4, mid)).toBe(false);
    expect(markExplored(g, 0, 0, 20)).toBe(false);
    expect(markExplored(g, 9999, 9999, 20)).toBe(false);
    expect(() => markExplored(g, -WORLD_HALF, -WORLD_HALF, 30)).not.toThrow();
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
    expect(parseSettings('{"showFps": true}').settings).toEqual({ ...DEFAULT_SETTINGS, showFps: true });
    expect(parseSettings('{"palette": "red_green"}').settings.palette).toBe('red_green');
    expect(parseSettings('{"palette": "purple"}').settings.palette).toBe('standard');
    expect(parseSettings('{"quality": "high"}').settings).toEqual({ ...DEFAULT_SETTINGS, quality: 'high' });
    expect(parseSettings('{"quality": "ultra"}').settings.quality).toBe('medium');
    expect(parseSettings('{"effects": false}').settings.quality).toBe('low');
    expect(parseSettings('{"effects": true}').settings.quality).toBe('medium');
    expect(parseSettings('{"music": 7, "uiScale": 0.1}').settings).toMatchObject({ music: 1, uiScale: 0.8 });
  });

  it('keeps valid key bindings, defaults the rest, and swaps on a clash', () => {
    const s = parseSettings(JSON.stringify({ keys: { interact: 'KeyF', jump: 'Escape', scan: 42 } })).settings;
    expect(s.keys).toEqual({ ...DEFAULT_BINDINGS, interact: 'KeyF' });
    // Taking another action's key hands that action your old one.
    const swapped = rebind(DEFAULT_BINDINGS, 'interact', 'KeyF');
    expect(swapped.interact).toBe('KeyF');
    expect(swapped.dodge).toBe('KeyE');
    expect(rebind(DEFAULT_BINDINGS, 'sprint', 'ShiftRight').alt).toBe('ShiftLeft');
    expect(() => rebind(DEFAULT_BINDINGS, 'jump', 'Digit3')).toThrow(/can't be bound/);
    expect(bindable('Escape')).toBe(false);
  });
});

describe('statuses', () => {
  it('times out, antitox blocks poison, environment derives cold vs freezing', async () => {
    const { applyTimed, derived, effects, stepTimed } = await import('./status');
    let t = applyTimed({}, 'poisoned', 5);
    expect(effects(t, []).dps).toBe(3);
    t = stepTimed(t, 6);
    expect(t).toEqual({});
    expect(applyTimed({ antitox: 10 }, 'poisoned', 5)).toEqual({ antitox: 10 });
    const env = { frost: true, night: false, blizzard: false, warm: false, pressurised: false, encumbered: false, inVoid: false, irradiated: false };
    expect(derived(env)).toEqual(['cold']);
    expect(derived({ ...env, night: true })).toEqual(['freezing']);
    expect(derived({ ...env, night: true, warm: true })).toEqual([]);
    expect(effects({ morale: 10 }, []).xpMult).toBe(1.5);
    expect(derived({ ...env, warm: true, pressurised: true })).toEqual(['pressurised']);
  });
});
