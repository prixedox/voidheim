import { describe, expect, it } from 'vitest';
import { BUYS, buy, sell, SHOP } from './trader';
import { drink, TONICS } from './tonics';
import { FOODS } from './food';
import { RECIPES } from './recipes';
import { ITEMS } from './items';
import { PROCESSORS } from './stations';
import { BASE_CARRY, CARGO_BELT_CARRY, isEncumbered, maxCarry, newProgress, addGear, toggleEquip } from './progress';
import { effects } from './status';

describe('trader', () => {
  it('buys with data chips and refuses when short', () => {
    const coil = SHOP.find((o) => o.item === 'grav_coil')!;
    expect(buy({ data_chip: 10 }, coil)).toEqual({ ok: false, reason: 'Need 120 data chips (you have 10).' });
    expect(buy({ data_chip: 120 }, coil)).toEqual({ ok: true, inventory: { grav_coil: 1 } });
  });

  it('sells every unit of a treasure and nothing else', () => {
    expect(sell({ relic: 3, regolith: 2 }, 'relic')).toEqual({ ok: true, inventory: { regolith: 2, data_chip: 3 * (BUYS.relic as number) } });
    expect(sell({ regolith: 2 }, 'regolith').ok).toBe(false);
    expect(sell({}, 'relic').ok).toBe(false);
  });

  it('only stocks and buys real items', () => {
    for (const o of SHOP) expect(o.item in ITEMS).toBe(true);
    for (const i of Object.keys(BUYS)) expect(i in ITEMS).toBe(true);
  });
});

describe('tonics', () => {
  it('heal, grant statuses, and antitox cures poison', () => {
    expect(drink('healing_tonic', {}).heal).toBe(50);
    expect(drink('vigor_tonic', {}).timed.vigor).toBe(300);
    const cured = drink('antitox', { poisoned: 20 });
    expect(cured.timed.poisoned).toBeUndefined();
    expect(cured.timed.antitox).toBe(300);
    expect(effects({ vigor: 10 }, []).staminaRegenMult).toBeCloseTo(1.6);
  });

  it('every tonic is fermented from some base', () => {
    const made = Object.values(PROCESSORS.fermenter.recipes).map((r) => r?.[0]);
    for (const t of Object.keys(TONICS)) expect(made).toContain(t);
  });
});

describe('food tiers', () => {
  it('every meal recipe makes a real food, and the wastes outclass the plains', () => {
    for (const r of RECIPES.filter((x) => x.station === 'stove' && x.output.kind === 'item' && !x.id.startsWith('base_'))) {
      expect(r.output.kind === 'item' && r.output.item in FOODS).toBe(true);
    }
    expect(FOODS.ember_chili.health).toBeGreaterThan(FOODS.seared_protein.health * 2);
    expect(FOODS.void_noodles.stamina).toBeGreaterThan(FOODS.stim_gel.stamina * 2);
  });
});

describe('carry', () => {
  it('a Cargo Belt and a Burden Tonic each raise the limit', () => {
    let p = newProgress();
    expect(maxCarry(p)).toBe(BASE_CARRY);
    p = addGear(p, 'cargo_belt');
    p = toggleEquip(p, p.gear[p.gear.length - 1].uid);
    expect(maxCarry(p)).toBe(BASE_CARRY + CARGO_BELT_CARRY);
    const heavy = { ...p, inventory: { regolith: BASE_CARRY + CARGO_BELT_CARRY + 50 } };
    expect(isEncumbered(heavy)).toBe(true);
    expect(isEncumbered(heavy, 150)).toBe(false);
  });
});
