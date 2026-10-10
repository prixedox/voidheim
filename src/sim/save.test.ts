import { describe, expect, it } from 'vitest';
import { parseSave, SAVE_VERSION, type SaveData } from './save';
import { encodeExplored, newExplored } from './explore';

const good: SaveData = {
  version: SAVE_VERSION,
  seed: 7,
  player: { x: 1, y: 3.2, z: 2 },
  progress: { inventory: { regolith: 3 }, tools: ['multitool'], equipped: 'multitool', o2Tanks: 1 },
  pieces: [{ kind: 'wall', x: 1, z: 2, rot: 1, hp: 150, y: 2.8 }],
  time: 100,
  bossesDefeated: ['brood_mother'],
  caches: [{ id: 1, x: 5, z: 6, inventory: { ferrite: 2 } }],
  foods: [{ item: 'ration', remaining: 120 }],
  explored: encodeExplored(newExplored()),
  stats: { deaths: 1, kills: 4, crafted: 2 },
};

const bad = (patch: object) => JSON.stringify({ ...good, ...patch });

describe('save v2', () => {
  it('round-trips', () => {
    expect(parseSave(JSON.stringify(good))).toEqual(good);
  });

  it('rejects tampered data with a pointed message', () => {
    expect(() => parseSave(bad({ version: 3 }))).toThrow(/version/);
    expect(() => parseSave(bad({ pieces: [{ kind: 'castle', x: 0, z: 0, rot: 0, hp: 1 }] }))).toThrow(/pieces\[0\]\.kind/);
    expect(() => parseSave(bad({ pieces: [{ kind: 'wall', x: 0, z: 0, rot: 0, hp: -5 }] }))).toThrow(/pieces\[0\]\.hp/);
    expect(() => parseSave(bad({ pieces: [{ kind: 'wall', x: 0, z: 0, rot: 0, hp: 9999 }] }))).toThrow(/pieces\[0\]\.hp/);
    expect(() => parseSave(bad({ pieces: [{ kind: 'wall', x: 0, z: 0, rot: 0, hp: 5, y: 'high' }] }))).toThrow(/pieces\[0\]\.y/);
    expect(() => parseSave(bad({ player: { x: 1, z: 2 } }))).toThrow(/player\.y/);
    expect(() => parseSave(bad({ bossesDefeated: ['dragon'] }))).toThrow(/bossesDefeated\[0\]/);
    expect(() => parseSave(bad({ caches: [{ id: 1, x: 0, z: 0, inventory: { gold: 1 } }] }))).toThrow(/caches\[0\]\.inventory\.gold/);
    expect(() => parseSave(bad({ foods: [{ item: 'pizza', remaining: 5 }] }))).toThrow(/foods\[0\]\.item/);
    expect(() => parseSave(bad({ explored: 'nope!' }))).toThrow(/explored/);
    expect(() => parseSave(bad({ progress: { ...good.progress, equipped: 'crystal_lance' } }))).toThrow(/equipped/);
  });
});

describe('save v1 migration', () => {
  const v1 = {
    version: 1,
    seed: 7,
    player: { x: 1, z: 2 },
    progress: { inventory: { regolith: 3, hive_core: 1 }, tools: ['multitool', 'crystal_lance'], equipped: 'crystal_lance', o2Tanks: 0 },
    pieces: [{ kind: 'generator', x: 11, z: 13, rot: 0 }],
    time: 500,
    queenDefeated: true,
  };

  it('keeps progress and pieces, gives pieces full HP, and marks a beaten queen as game complete', () => {
    const s = parseSave(JSON.stringify(v1));
    expect(s.version).toBe(SAVE_VERSION);
    expect(s.progress.tools).toEqual(['multitool', 'crystal_lance']);
    expect(s.progress.inventory).toEqual({ regolith: 3, hive_core: 1 });
    expect(s.pieces).toEqual([{ kind: 'generator', x: 11, z: 13, rot: 0, hp: 150, y: null }]);
    expect(s.bossesDefeated).toEqual(['brood_mother', 'queen']);
    expect(s.caches).toEqual([]);
    expect(s.explored).toBe('');
    expect(s.player).toEqual({ x: 1, y: null, z: 2 });
  });

  it('an unfinished v1 save has no bosses defeated', () => {
    expect(parseSave(JSON.stringify({ ...v1, queenDefeated: false })).bossesDefeated).toEqual([]);
  });
});
