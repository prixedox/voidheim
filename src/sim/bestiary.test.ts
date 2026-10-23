import { describe, expect, it } from 'vitest';
import { CREATURES, SPAWNS, type CreatureKind } from './creatures';
import { availableRaids, pickRaid, RAIDS } from './raids';
import { addGear, armorSet, gearStaminaRegen, hasEffect, newProgress, toggleEquip, totalArmor, type Progress } from './progress';
import type { GearId } from './gear';
import { parseSave } from './save';
import { ITEMS } from './items';

const wear = (p: Progress, ids: GearId[]) => ids.reduce((q, id) => {
  const next = addGear(q, id);
  return toggleEquip(next, next.gear[next.gear.length - 1].uid);
}, p);

describe('bestiary', () => {
  it('has about 35 kinds, and every spawn and raid names a real one', () => {
    expect(Object.keys(CREATURES).length).toBeGreaterThanOrEqual(35);
    for (const t of Object.values(SPAWNS)) for (const [k] of [...t.day, ...t.night]) expect(k in CREATURES).toBe(true);
    for (const r of RAIDS) for (const k of r.roster) expect(k in CREATURES).toBe(true);
  });

  it('tameable creatures forage real items; only the Dune Runner is ridden', () => {
    const tame = (Object.entries(CREATURES) as [CreatureKind, (typeof CREATURES)[CreatureKind]][]).filter(([, d]) => d.tame);
    expect(tame.map(([k]) => k).sort()).toEqual(['drifter', 'dune_runner', 'strider', 'tusker']);
    for (const [, d] of tame) {
      expect(d.behaviour).toBe('passive');
      expect(d.tame && d.tame.food in ITEMS).toBe(true);
      for (const item of Object.keys(d.tame?.forage ?? {})) expect(item in ITEMS).toBe(true);
    }
    expect(tame.filter(([, d]) => d.mount).map(([k]) => k)).toEqual(['dune_runner']);
  });

  it('drops are real items', () => {
    for (const d of Object.values(CREATURES)) for (const drop of d.drops) expect(drop.item in ITEMS).toBe(true);
  });
});

describe('raids', () => {
  it('unlock as bosses fall, and the newest tier comes up more often', () => {
    expect(availableRaids([]).every((r) => r.after === null)).toBe(true);
    expect(availableRaids(['brood_mother', 'elder', 'leviathan', 'wyrm']).length).toBe(RAIDS.length);
    const counts = new Map<string, number>();
    for (let i = 0; i < 1000; i++) {
      const r = pickRaid(['brood_mother'], i / 1000);
      counts.set(r.name, (counts.get(r.name) ?? 0) + 1);
    }
    expect(counts.get('Brute charge') as number).toBeGreaterThan(counts.get('Skitter swarm') as number);
    expect(counts.has('Bog rising')).toBe(false);
  });
});

describe('capes and armour sets', () => {
  it('a full set gives its bonus; a mixed set gives none', () => {
    const ironite = wear(newProgress(), ['ironite_helm', 'ironite_plate', 'ironite_greaves']);
    expect(armorSet(ironite)).toBe('ironite');
    const mixed = wear(newProgress(), ['ironite_helm', 'ironite_plate', 'duralloy_greaves']);
    expect(armorSet(mixed)).toBeNull();
    const frost = wear(newProgress(), ['frost_helm', 'frost_plate', 'frost_greaves']);
    expect(hasEffect(frost, 'thermal')).toBe(true);
    const base = totalArmor(wear(newProgress(), ['ironite_helm', 'ironite_plate']));
    expect(totalArmor(ironite)).toBeGreaterThan(base * 1.1);
  });

  it('capes take the back slot, alongside a utility item', () => {
    const p = wear(newProgress(), ['shard_cape', 'filter_mask']);
    expect(hasEffect(p, 'vigor')).toBe(true);
    expect(hasEffect(p, 'filter')).toBe(true);
    expect(gearStaminaRegen(p)).toBeCloseTo(1.3);
  });
});

describe('save migration', () => {
  it('older saves without the new skills or tamed kinds still load', async () => {
    const { default: fixture } = await import('./save.test.fixture');
    const old = JSON.parse(JSON.stringify(fixture));
    delete old.skills.polearms;
    delete old.skills.sneak;
    old.tamed = [{ x: 1, z: 2, stars: 0, fed: 5 }];
    const s = parseSave(JSON.stringify(old));
    expect(s.skills.polearms).toBe(0);
    expect(s.tamed[0]).toEqual({ kind: 'drifter', x: 1, z: 2, saddled: false, stars: 0, fed: 5 });
  });
});
