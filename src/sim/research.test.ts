import { describe, expect, it } from 'vitest';
import {
  analyse, APEX_FOR_TIER, apexSample, creatureTier, newResearch, pieceTech, recipeTech, research, researchProblem, scan, scanValue,
  specimenValue, START_TECH, TECH_IDS, TECH_NODES, type TechId,
} from './research';
import { RECIPES } from './recipes';
import { PIECE_KINDS } from './build';
import { ITEMS, type Item } from './items';
import { CREATURES, SPAWNS, type CreatureKind } from './creatures';
import { NODE_DEFS, type NodeKind } from './nodes';
import { parseSave } from './save';
import good from './save.test.fixture';

describe('tech tree', () => {
  it('unlocks every recipe but meals, and every piece, exactly once', () => {
    const meals = RECIPES.filter((r) => r.station === 'stove' && !r.id.startsWith('base_')).map((r) => r.id);
    for (const r of RECIPES) expect(recipeTech(r.id) === null, r.id).toBe(meals.includes(r.id));
    for (const k of PIECE_KINDS) expect(() => pieceTech(k), k).not.toThrow();
    const ids = new Set(RECIPES.map((r) => r.id));
    for (const id of TECH_IDS) for (const r of TECH_NODES[id].recipes) expect(ids.has(r), `${id} → ${r}`).toBe(true);
  });

  it('has no loops, and every node can be reached from the starting tech', () => {
    const done = new Set<TechId>(START_TECH);
    for (let pass = 0; pass < TECH_IDS.length; pass++) {
      for (const id of TECH_IDS) if ((TECH_NODES[id].requires as TechId[]).every((q) => done.has(q))) done.add(id);
    }
    expect(TECH_IDS.filter((id) => !done.has(id))).toEqual([]);
  });

  it('first scans of a tier, one specimen of each creature and the previous Apex sample pay for that tier', () => {
    const creatures = (Object.keys(CREATURES) as CreatureKind[]).filter((k) => [...Object.values(SPAWNS)].some((s) => [...s.day, ...s.night].some(([c]) => c === k)));
    for (let t = 0; t <= 4; t++) {
      const cost = TECH_IDS.filter((id) => TECH_NODES[id].tier === t).reduce((s, id) => s + TECH_NODES[id].cost, 0);
      const scans = creatures.filter((k) => creatureTier(k) === t).reduce((s, k) => s + scanValue({ kind: 'creature', creature: k }) + (`trophy_${k}` in ITEMS ? (specimenValue(`trophy_${k}` as Item) ?? 0) : 0), 0)
        + (Object.keys(NODE_DEFS) as NodeKind[]).filter((k) => NODE_DEFS[k].tier === t).reduce((s, k) => s + scanValue({ kind: 'node', node: k }), 0);
      const sample = t > 0 ? apexSample(APEX_FOR_TIER[t - 1]) : 0;
      expect(scans + sample, `tier ${t} costs ${cost}`).toBeGreaterThanOrEqual(cost);
    }
  });

  it('every creature specimen can be analysed', () => {
    for (const item of Object.keys(ITEMS) as Item[]) if (item.startsWith('trophy_')) expect(specimenValue(item), item).not.toBeNull();
  });
});

describe('research', () => {
  it('scans pay once per kind; research spends data and needs its prerequisites and Apex', () => {
    let r = newResearch();
    const first = scan(r, { kind: 'creature', creature: 'skitter' });
    expect(first.gained).toBe(10);
    expect(scan(first.research, { kind: 'creature', creature: 'skitter' }).gained).toBe(0);
    r = { ...first.research, data: 100 };
    expect(researchProblem(r, 'duralloy_edges', [])).toMatch(/Needs Alloys/);
    expect(researchProblem(r, 'smelting', [])).toBeNull();
    r = research(r, 'smelting', []);
    expect(r.data).toBe(90);
    expect(researchProblem(r, 'alloys', [])).toMatch(/Apex/);
    expect(researchProblem(r, 'alloys', ['brood_mother'])).toBeNull();
    expect(() => research(r, 'alloys', [])).toThrow(/Apex/);
  });

  it('analysing a specimen pays by the creature\'s tier', () => {
    const { research: r, gained } = analyse(newResearch(), { trophy_skitter: 1 }, 'trophy_skitter');
    expect(gained).toBe(8);
    expect(r.data).toBe(8);
    expect(() => analyse(newResearch(), {}, 'trophy_skitter')).toThrow(/No trophy_skitter/);
    expect(() => analyse(newResearch(), { regolith: 5 }, 'regolith')).toThrow(/can't analyse/);
  });

  it('characters from before research keep the tech for the gear they own', () => {
    const v5 = { ...good, version: 5, progress: { ...good.progress, gear: [...good.progress.gear, { uid: 3, id: 'ironite_sword', quality: 1, durability: 10 }], nextUid: 4 } };
    delete (v5.progress as Partial<typeof v5.progress>).research;
    delete (v5.progress as Partial<typeof v5.progress>).modules;
    const s = parseSave(JSON.stringify(v5));
    expect(s.progress.research.unlocked).toEqual(expect.arrayContaining([...START_TECH, 'ironite_arms', 'life_support_1']));
    expect(s.progress.modules).toEqual([]);
  });
});
