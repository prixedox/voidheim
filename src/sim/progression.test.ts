import { describe, expect, it } from 'vitest';
import { GEAR, GEAR_IDS, GEAR_LINES, maxDurability, nextInLine, scaledDamage } from './gear';
import { addGear, carryWeight, equippedIn, isEncumbered, newProgress, teleportEnergy, toggleEquip, totalArmor, wear, type Progress } from './progress';
import { craft, gearRecipe, RECIPES, repair, upgrade, upgradeCost, upgradeLevel, type StationLevels } from './recipes';
import { ITEMS } from './items';
import { PIECES } from './build';
import {
  collectStove, cookStage, newProcessor, newStove, plantProblem, plotRipe, processorBusy, stepBurner, stepPlot, stepProcessor, stepStove, transfer,
  COOK_SECONDS, BURN_SECONDS, PROCESSORS, type ProcessorState, type StoveState,
} from './stations';
import { damageMultiplier, newSkills, raiseSkill, xpForLevel } from './skills';
import { newResearch, TECH_IDS } from './research';

const stations = (fabricator: number, stove = 0, forge = 0): StationLevels => ({ fabricator, stove, forge });
/** Everything in stock and everything researched. */
const rich = (): Progress => ({
  ...newProgress(),
  inventory: Object.fromEntries(Object.keys(ITEMS).map((i) => [i, 200])),
  research: { ...newResearch(), unlocked: [...TECH_IDS] },
});

describe('gear lines', () => {
  it('a line\'s later items are refits: crafted only from the one before, in place, with their research and station', () => {
    expect(craft(rich(), 'ironite_sword', stations(4))).toEqual({ ok: false, reason: 'Refit a Duralloy Blade into it (Upgrade tab)' });
    const made = craft(rich(), 'duralloy_blade', stations(2));
    if (!made.ok) throw new Error(made.reason);
    const uid = made.progress.gear.at(-1)!.uid;
    expect(upgrade(made.progress, uid, stations(2)).ok).toBe(false);
    const unresearched = { ...made.progress, research: newResearch() };
    expect(upgrade(unresearched, uid, stations(3))).toMatchObject({ ok: false, reason: expect.stringMatching(/Research Ironite Arms/) });
    const up = upgrade(made.progress, uid, stations(3));
    if (!up.ok) throw new Error(up.reason);
    expect(up.progress.gear.find((x) => x.uid === uid)).toEqual({ uid, id: 'ironite_sword', quality: 1, durability: maxDurability(GEAR.ironite_sword, 1) });
    expect(up.progress.inventory.ironite).toBe(200 - (gearRecipe('ironite_sword').cost.ironite ?? 0));
    expect(up.progress.gear).toHaveLength(made.progress.gear.length);
  });

  it('every line item needs a station level no lower than the item before it at the same station, and has no quality levels', () => {
    for (const line of GEAR_LINES) {
      for (let i = 0; i < line.length; i++) {
        expect(GEAR[line[i]].maxQuality, line[i]).toBe(1);
        expect(nextInLine(line[i])).toBe(line[i + 1] ?? null);
        const [r, before] = [gearRecipe(line[i]), i > 0 ? gearRecipe(line[i - 1]) : null];
        if (before && before.station === r.station) expect(r.level, line[i]).toBeGreaterThanOrEqual(before.level);
      }
    }
  });
});

describe('catalogue', () => {
  it('every gear has a recipe, and every recipe only uses known items', () => {
    for (const id of GEAR_IDS) expect(() => gearRecipe(id)).not.toThrow();
    for (const r of RECIPES) for (const item of Object.keys(r.cost)) expect(item in ITEMS).toBe(true);
    for (const p of Object.values(PIECES)) for (const item of Object.keys(p.cost)) expect(item in ITEMS).toBe(true);
    expect(new Set(RECIPES.map((r) => r.id)).size).toBe(RECIPES.length);
  });
});

describe('gear & equipment', () => {
  it('starts with a multitool in hand', () => {
    expect(equippedIn(newProgress(), 'hand')?.id).toBe('multitool');
  });

  it('two-handed weapons and shields exclude each other; toggling unequips', () => {
    let p = addGear(addGear(newProgress(), 'duralloy_buckler'), 'ironite_maul');
    const shield = p.gear[1].uid;
    const maul = p.gear[2].uid;
    p = toggleEquip(p, shield);
    expect(equippedIn(p, 'offhand')?.id).toBe('duralloy_buckler');
    p = toggleEquip(p, maul);
    expect(equippedIn(p, 'hand')?.id).toBe('ironite_maul');
    expect(equippedIn(p, 'offhand')).toBeNull();
    p = toggleEquip(p, shield);
    expect(equippedIn(p, 'hand')).toBeNull();
    p = toggleEquip(p, shield);
    expect(equippedIn(p, 'offhand')).toBeNull();
  });

  it('armor counts only unbroken worn pieces; quality scales damage', () => {
    let p = addGear(newProgress(), 'hide_vest');
    const vest = p.gear[1].uid;
    p = toggleEquip(p, vest);
    expect(totalArmor(p)).toBe(3);
    p = wear(p, vest, 9999);
    expect(totalArmor(p)).toBe(0);
    expect(scaledDamage(GEAR.duralloy_blade, 3).slash).toBeCloseTo(42);
  });

  it('weight and encumbrance', () => {
    const p = { ...newProgress(), inventory: { regolith: 299 } };
    expect(carryWeight(p)).toBe(301);
    expect(isEncumbered(p)).toBe(true);
  });
});

describe('teleport pads', () => {
  it('take any load and draw 60 kJ per 25 kg carried, at least one load', () => {
    const light = { ...newProgress(), gear: [], inventory: {} };
    expect(teleportEnergy(light)).toBe(60);
    expect(teleportEnergy({ ...light, inventory: { ferrite: 26 } })).toBe(180);
  });
});

describe('recipes & stations', () => {
  it('needs the research, then the right station level', () => {
    expect(craft({ ...rich(), research: newResearch() }, 'duralloy_blade', stations(4))).toEqual({ ok: false, reason: 'Research Duralloy Edges at a Survey Lab first' });
    expect(craft(rich(), 'duralloy_blade', stations(1))).toEqual({ ok: false, reason: 'Needs Fabricator level 2 (this one is level 1)' });
    expect(craft(rich(), 'void_blade', stations(4))).toEqual({ ok: false, reason: 'Needs a Crystal Forge nearby' });
    const r = craft(rich(), 'duralloy_blade', stations(2));
    expect(r.ok && r.progress.gear.at(-1)?.id).toBe('duralloy_blade');
  });

  it('O2 tanks go in order', () => {
    expect(craft(rich(), 'o2tank_2', stations(4)).ok).toBe(false);
    const one = craft(rich(), 'o2tank_1', stations(4));
    if (!one.ok) throw new Error(one.reason);
    expect(one.progress.o2Tanks).toBe(1);
    expect(craft(one.progress, 'o2tank_1', stations(4)).ok).toBe(false);
  });

  it('upgrades raise quality and need a higher station; repair is free at the crafting level', () => {
    const made = craft(rich(), 'plasma_pistol', stations(2));
    if (!made.ok) throw new Error(made.reason);
    const uid = made.progress.gear.at(-1)!.uid;
    expect(upgradeLevel('plasma_pistol', 2)).toBe(3);
    expect(upgrade(made.progress, uid, stations(2)).ok).toBe(false);
    const up = upgrade(made.progress, uid, stations(3));
    if (!up.ok) throw new Error(up.reason);
    const g = up.progress.gear.find((x) => x.uid === uid)!;
    expect(g.quality).toBe(2);
    expect(g.durability).toBe(maxDurability(GEAR.plasma_pistol, 2));
    expect(up.progress.inventory.duralloy).toBe(200 - (gearRecipe('plasma_pistol').cost.duralloy ?? 0) - (upgradeCost('plasma_pistol').duralloy ?? 0));
    const worn = wear(up.progress, uid, 100);
    const fixed = repair(worn, uid, stations(2));
    expect(fixed.ok && fixed.progress.gear.find((x) => x.uid === uid)!.durability).toBe(g.durability);
    expect(repair(worn, uid, stations(0)).ok).toBe(false);
  });

  it('smelter turns ore into ingots on power alone, and holds while unpowered', () => {
    let s: ProcessorState = { ...newProcessor('smelter'), queue: ['ferrite', 'salvage', 'ferrite'] };
    expect(processorBusy(s)).toBe(true);
    expect(stepProcessor(s, 999, false)).toBe(s);
    s = stepProcessor(s, PROCESSORS.smelter.seconds * 2 + 1, true);
    expect(s.output).toEqual({ ferrite_bar: 1, ironite: 1 });
    expect(s.queue).toEqual(['ferrite']);
  });

  it('the blast furnace also needs carbon flux', () => {
    const kiln = stepProcessor({ ...newProcessor('kiln'), queue: ['sporewood', 'sporewood'] }, PROCESSORS.kiln.seconds * 2 + 0.1, true);
    expect(kiln.output).toEqual({ carbon: 2 });
    const noFlux = { ...newProcessor('furnace'), queue: ['argentite_ore' as const] };
    expect(processorBusy(noFlux)).toBe(false);
    expect(stepProcessor(noFlux, 999, true).output).toEqual({});
    const hot = stepProcessor({ ...noFlux, fuel: 1 }, PROCESSORS.furnace.seconds + 0.1, true);
    expect(hot.output).toEqual({ argentite: 1 });
    expect(() => stepProcessor({ ...newProcessor('kiln'), queue: ['ferrite'] }, 99, true)).toThrow(/not something it processes/);
  });

  it('stove cooks, then burns', () => {
    let s: StoveState = { ...newStove(), slots: [{ item: 'protein', t: 0 }, { item: 'frost_meat', t: 0 }] };
    s = stepStove(s, COOK_SECONDS + 1);
    expect(cookStage(s.slots[0])).toBe('done');
    const first = collectStove(s);
    expect(first.items).toEqual({ seared_protein: 1, frost_jerky: 1 });
    s = stepStove({ ...newStove(), slots: [{ item: 'protein', t: 0 }] }, COOK_SECONDS + BURN_SECONDS + 1);
    expect(collectStove(s).items).toEqual({ charred_meat: 1 });
  });

  it('burner burns fuel; plots ripen', () => {
    const b = stepBurner({ kind: 'burner', fuel: 2, burn: 0 }, 1);
    expect(b.fuel).toBe(1);
    expect(stepBurner(b, 200).fuel).toBe(0);
    expect(plotRipe(stepPlot({ kind: 'plot', crop: 'tuber', t: 0 }, 400, true))).toBe(true);
    expect(plotRipe(stepPlot({ kind: 'plot', crop: 'tuber', t: 0 }, 400, false))).toBe(false);
    expect(plotRipe(stepPlot({ kind: 'plot', crop: null, t: 0 }, 400, true))).toBe(false);
    expect(plantProblem('tuber', false)).toBeNull();
    expect(plantProblem('tuber', true)).toMatch(/Too cold/);
    expect(plantProblem('frostcap', false)).toMatch(/only grows/);
    expect(plantProblem('frostcap', true)).toBeNull();
  });

  it('chest transfer respects kind cap', () => {
    const r = transfer({ regolith: 5 }, {}, 'regolith', 5);
    expect(r).toEqual({ ok: true, from: {}, to: { regolith: 5 } });
    expect(transfer({ regolith: 5 }, { biomass: 1 }, 'regolith', 1, 1)).toEqual({ ok: false, reason: 'Chest is full' });
  });
});

describe('skills', () => {
  it('raise with xp across levels, and cap', () => {
    let s = raiseSkill(newSkills(), 'blades', xpForLevel(0) + xpForLevel(1) / 2);
    expect(s.blades).toBeCloseTo(1.5);
    s = raiseSkill(s, 'clubs', 1e9);
    expect(s.clubs).toBe(100);
    expect(damageMultiplier(s, 'clubs')).toBeCloseTo(1.2);
    expect(() => raiseSkill(s, 'blades', -1)).toThrow(/negative/);
  });
});
