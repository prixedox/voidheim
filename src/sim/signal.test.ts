import { describe, expect, it } from 'vitest';
import { BOSS_IDS, lairPosition, type BossId } from './bosses';
import { DUNGEON_KINDS } from './dungeon';
import { generatePois, POI_DUNGEON } from './poi';
import { findLog, holderLog, LOG_IDS, relayLog, type LogId } from './signal';
import { parseSave } from './save';
import good from './save.test.fixture';

describe('Holder logs', () => {
  it('has fourteen distinct logs, each with a title and text', () => {
    expect(new Set(LOG_IDS).size).toBe(14);
    for (const id of LOG_IDS) expect(holderLog(id).text.length, id).toBeGreaterThan(40);
  });

  it('every log can be found on every seed: each relay holds its own, and every dungeon kind has an entrance', () => {
    for (let seed = 1; seed <= 6; seed++) {
      const s = seed * 7919;
      const lairs = Object.fromEntries(BOSS_IDS.map((b) => [b, lairPosition(s, b)])) as Record<BossId, { x: number; z: number }>;
      const pois = generatePois(s, lairs);
      const found = new Set<LogId>(pois.filter((p) => p.kind === 'spire').map((p) => relayLog(pois, p)));
      for (const p of pois) {
        const kind = POI_DUNGEON[p.kind];
        if (kind) found.add(`site:${kind}`);
      }
      expect([...found].sort(), `seed ${s}`).toEqual([...LOG_IDS].sort());
    }
    expect(DUNGEON_KINDS.every((k) => LOG_IDS.includes(`site:${k}`))).toBe(true);
  });

  it('records a log once', () => {
    const logs = findLog([], 'site:hive');
    expect(logs).toEqual(['site:hive']);
    expect(findLog(logs!, 'site:hive')).toBeNull();
  });

  it('refuses a POI that is not a relay', () => {
    expect(() => relayLog([], { id: 1, kind: 'ruin', x: 0, z: 0, rot: 0, biome: 'plains' })).toThrow(/not a Signal Relay/);
  });
});

describe('Holder logs in saves', () => {
  const withResearch = (research: object) => JSON.stringify({ ...good, progress: { ...good.progress, research } });

  it('round-trips, and reads saves from 5.0 as having found none', () => {
    expect(parseSave(JSON.stringify(good)).progress.research.logs).toEqual(good.progress.research.logs);
    const { logs: _, ...before } = good.progress.research;
    expect(parseSave(withResearch(before)).progress.research.logs).toEqual([]);
  });

  it('rejects unknown logs', () => {
    expect(() => parseSave(withResearch({ ...good.progress.research, logs: ['relay:brood_mother:2'] }))).toThrow(/logs\[0\]/);
  });
});
