// Pacing model: walks the ladder with the real numbers and prints what each tier asks of the player, so a
// balance change shows up as numbers to compare. The assertions only guard the bounds that keep the game
// finishable; the printed table is for reading, not for passing.
import { describe, expect, it } from 'vitest';
import { APEX_FOR_TIER, apexSample, creatureTier, OBSERVE_SHARE, scanValue, TECH_IDS, TECH_NODES } from './research';
import { CREATURES, SPAWNS, type CreatureKind } from './creatures';
import { NODE_DEFS, type NodeKind } from './nodes';
import { GEAR, GEAR_LINES } from './gear';
import { gearRecipe } from './recipes';
import { FOODS } from './food';
import { RECLAIM_GROWTH, RECLAIM_MAX_RADIUS } from './reclaim';

const TIERS = [0, 1, 2, 3, 4];

/**
 * Survey data a tier is sure to give: observing each of its creatures (first scan plus the observe share),
 * a first scan of each node, and the Apex before it. Specimens drop by chance, so they don't count here.
 */
function dataOffered(t: number): number {
  const creatures = (Object.keys(CREATURES) as CreatureKind[]).filter((k) => Object.values(SPAWNS).some((s) => [...s.day, ...s.night].some(([c]) => c === k)) && creatureTier(k) === t);
  const scans = creatures.reduce((s, k) => s + scanValue({ kind: 'creature', creature: k }) * (1 + OBSERVE_SHARE), 0);
  const nodes = (Object.keys(NODE_DEFS) as NodeKind[]).filter((k) => NODE_DEFS[k].tier === t).reduce((s, k) => s + scanValue({ kind: 'node', node: k }), 0);
  return scans + nodes + (t > 0 ? apexSample(APEX_FOR_TIER[t - 1]) : 0);
}

const dataCost = (t: number) => TECH_IDS.filter((id) => TECH_NODES[id].tier === t).reduce((s, id) => s + TECH_NODES[id].cost, 0);

describe('pacing', () => {
  it('reports what each tier asks for', () => {
    const rows = TIERS.map((t) => ({
      tier: t,
      'tech data': dataCost(t),
      'data offered': dataOffered(t),
      // Above 1, a player can research the whole tier from what the tier gives; below, they must choose.
      'offered / cost': +(dataOffered(t) / Math.max(1, dataCost(t))).toFixed(2),
    }));
    console.table(rows);
    for (const r of rows) expect(r['offered / cost'], `tier ${r.tier}`).toBeGreaterThanOrEqual(1);
  });

  it('reports what each gear line costs to take to its end', () => {
    const rows = GEAR_LINES.map((line) => {
      const total: Record<string, number> = {};
      for (const id of line) for (const [item, n] of Object.entries(gearRecipe(id).cost)) total[item] = (total[item] ?? 0) + (n as number);
      return { line: GEAR[line[0]].name, steps: line.length, 'items in all': Object.values(total).reduce((a, b) => a + b, 0) };
    });
    console.table(rows);
    for (const r of rows) expect(r['items in all'], r.line).toBeLessThan(200);
  });

  it('reports meal length and Reclaimer growth in game days', () => {
    const DAY = 360;
    const meals = Object.entries(FOODS).map(([item, f]) => ({ meal: item, minutes: +(f.duration / 60).toFixed(1), health: f.health, stamina: f.stamina }));
    console.table(meals);
    const daysToFull = RECLAIM_MAX_RADIUS / RECLAIM_GROWTH;
    console.log(`A Reclaimer reaches ${RECLAIM_MAX_RADIUS} m in ${daysToFull.toFixed(1)} days (${((daysToFull * DAY) / 60).toFixed(0)} minutes of play).`);
    // Long enough to feel earned, short enough to see within a session or two.
    expect(daysToFull).toBeGreaterThan(1);
    expect(daysToFull).toBeLessThan(6);
  });
});
