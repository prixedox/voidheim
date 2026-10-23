import { describe, expect, it } from 'vitest';
import { parseSave, SAVE_VERSION, type SaveData } from './save';
import { encodeExplored, newExplored } from './explore';
import { newSkills } from './skills';

const good: SaveData = {
  version: SAVE_VERSION,
  seed: 7,
  player: { x: 1, y: 3.2, z: 2 },
  progress: {
    inventory: { regolith: 3 },
    gear: [{ uid: 1, id: 'multitool', quality: 1, durability: 50 }, { uid: 2, id: 'hide_vest', quality: 2, durability: 200 }],
    equipped: { hand: 1, chest: 2 },
    o2Tanks: 1,
    nextUid: 3,
  },
  skills: { ...newSkills(), blades: 12.5 },
  pieces: [
    { kind: 'wall', x: 1, z: 2, rot: 1, hp: 150, y: 2.8 },
    { kind: 'door', x: 3, z: 2, rot: 1, hp: 150, y: 0, open: true },
    { kind: 'smelter', x: 5, z: 5, rot: 0, hp: 200, y: 0, state: { kind: 'smelter', queue: ['ferrite'], fuel: 3, timer: 2, output: { ferrite_bar: 1 } } },
    { kind: 'chest', x: 7, z: 5, rot: 0, hp: 100, y: 0, state: { kind: 'chest', inventory: { biomass: 9 } } },
    { kind: 'portal', x: 9, z: 5, rot: 0, hp: 200, y: 0, state: { kind: 'portal', tag: 'home' } },
  ],
  time: 100,
  bossesDefeated: ['brood_mother'],
  caches: [{ id: 1, x: 5, z: 6, inventory: { ferrite: 2 }, gear: [{ uid: 9, id: 'shard_club', quality: 1, durability: 10 }], equipped: { hand: 9 } }],
  foods: [{ item: 'ration', remaining: 120 }],
  explored: encodeExplored(newExplored()),
  stats: { deaths: 1, kills: 4, crafted: 2 },
  world: { revealed: ['elder'], looted: [3], nests: [5, 6], vaults: [], summoned: ['elder'], depleted: [[12, 900]], dungeonChests: ['40:3'], cleared: [40] },
  tamed: [{ x: 3, z: 4, stars: 1, fed: 100 }],
  pins: [{ x: 10, z: 20, label: 'iron' }],
  hints: ['start'],
  statuses: { rested: 300 },
  spawn: { x: 4, z: 5 },
  terrain: { d: [1000, -20, 1001, 7], p: [1000] },
};

const bad = (patch: object) => JSON.stringify({ ...good, ...patch });
const badProgress = (patch: object) => bad({ progress: { ...good.progress, ...patch } });

describe('save v4', () => {
  it('round-trips', () => {
    expect(parseSave(JSON.stringify(good))).toEqual(good);
  });

  it('hands back argentite ore queued in an old smelter', () => {
    const smelter = { kind: 'smelter', x: 5, z: 5, rot: 0, hp: 200, y: 0, state: { kind: 'smelter', queue: ['argentite_ore', 'ferrite'], fuel: 3, timer: 0, output: {} } };
    const s = parseSave(bad({ pieces: [smelter] }));
    expect(s.pieces[0].state).toEqual({ kind: 'smelter', queue: ['ferrite'], fuel: 3, timer: 0, output: { argentite_ore: 1 } });
  });

  it('reads v3 saves as having untouched terrain; rejects bad terrain edits', () => {
    const { terrain: _, ...v3 } = good;
    const old = parseSave(JSON.stringify({ ...v3, version: 3 }));
    expect(old.terrain).toEqual({ d: [], p: [] });
    expect(old.world.depleted).toEqual([]);
    expect(old.world.dungeonChests).toEqual([]);
    expect(() => parseSave(bad({ world: { ...good.world, dungeonChests: ['x'] } }))).toThrow(/dungeonChests/);
    expect(() => parseSave(bad({ terrain: { d: [1, 2, 3], p: [] } }))).toThrow(/pairs/);
    expect(() => parseSave(bad({ terrain: { d: [], p: [-1] } }))).toThrow(/paved key/);
  });

  it('rejects tampered data with a pointed message', () => {
    expect(() => parseSave(bad({ version: 9 }))).toThrow(/version/);
    expect(() => parseSave(bad({ pieces: [{ kind: 'castle', x: 0, z: 0, rot: 0, hp: 1, y: 0 }] }))).toThrow(/pieces\[0\]\.kind/);
    expect(() => parseSave(bad({ pieces: [{ kind: 'wall', x: 0, z: 0, rot: 0, hp: 9999, y: 0 }] }))).toThrow(/pieces\[0\]\.hp/);
    expect(() => parseSave(bad({ pieces: [{ kind: 'smelter', x: 0, z: 0, rot: 0, hp: 5, y: 0 }] }))).toThrow(/pieces\[0\]\.state/);
    expect(() => parseSave(bad({ pieces: [{ kind: 'smelter', x: 0, z: 0, rot: 0, hp: 5, y: 0, state: { kind: 'smelter', queue: ['biomass'], fuel: 0, timer: 0, output: {} } }] }))).toThrow(/queue\[0\]/);
    expect(() => parseSave(bad({ pieces: [{ kind: 'wall', x: 0, z: 0, rot: 0, hp: 5, y: 0, state: { kind: 'chest', inventory: {} } }] }))).toThrow(/state\.kind/);
    expect(() => parseSave(bad({ player: { x: 1, z: 2 } }))).toThrow(/player\.y/);
    expect(() => parseSave(bad({ bossesDefeated: ['dragon'] }))).toThrow(/bossesDefeated\[0\]/);
    expect(() => parseSave(bad({ foods: [{ item: 'pizza', remaining: 5 }] }))).toThrow(/foods\[0\]\.item/);
    expect(() => parseSave(bad({ explored: 'nope!' }))).toThrow(/explored/);
    expect(() => parseSave(bad({ skills: { ...good.skills, blades: 500 } }))).toThrow(/skills\.blades/);
    expect(() => parseSave(badProgress({ equipped: { hand: 2 } }))).toThrow(/equipped\.hand/);
    expect(() => parseSave(badProgress({ equipped: { hand: 77 } }))).toThrow(/equipped\.hand/);
    expect(() => parseSave(badProgress({ nextUid: 2 }))).toThrow(/nextUid/);
    expect(() => parseSave(badProgress({ gear: [{ uid: 1, id: 'multitool', quality: 1, durability: 99999 }] }))).toThrow(/durability/);
    expect(() => parseSave(badProgress({ gear: [{ uid: 1, id: 'laser', quality: 1, durability: 1 }] }))).toThrow(/gear\[0\]\.id/);
    expect(() => parseSave(bad({ world: { ...good.world, revealed: ['god'] } }))).toThrow(/world\.revealed\[0\]/);
    expect(() => parseSave(bad({ pieces: [{ kind: 'wall', x: 0, z: 0, rot: 0, hp: 5, y: 0, open: true }] }))).toThrow(/pieces\[0\]\.open/);
    expect(() => parseSave(bad({ world: { ...good.world, depleted: [[1]] } }))).toThrow(/world\.depleted\[0\]/);
    expect(() => parseSave(bad({ tamed: [{ x: 0, z: 0, stars: 9, fed: 0 }] }))).toThrow(/tamed\[0\]\.stars/);
    expect(() => parseSave(bad({ pins: [{ x: 0, z: 0, label: 'x'.repeat(99) }] }))).toThrow(/pins\[0\]\.label/);
    expect(() => parseSave(bad({ statuses: { godmode: 5 } }))).toThrow(/statuses\.godmode/);
  });
});

describe('migration', () => {
  const v1 = {
    version: 1,
    seed: 7,
    player: { x: 1, z: 2 },
    progress: { inventory: { regolith: 3, hive_core: 1 }, tools: ['multitool', 'crystal_lance'], equipped: 'crystal_lance', o2Tanks: 0 },
    pieces: [{ kind: 'generator', x: 11, z: 13, rot: 0 }],
    time: 500,
    queenDefeated: true,
  };

  it('v1: tools become gear, pieces get full HP at ground level, a beaten queen finishes the ladder', () => {
    const s = parseSave(JSON.stringify(v1));
    expect(s.version).toBe(SAVE_VERSION);
    expect(s.progress.gear.map((g) => g.id)).toEqual(['multitool', 'crystal_lance']);
    expect(s.progress.equipped).toEqual({ hand: 2 });
    expect(s.progress.inventory).toEqual({ regolith: 3, hive_core: 1 });
    expect(s.pieces).toEqual([{ kind: 'generator', x: 11, z: 13, rot: 0, hp: 150, y: null }]);
    expect(s.bossesDefeated).toEqual(['brood_mother', 'elder', 'leviathan', 'wyrm', 'queen']);
    expect(s.player).toEqual({ x: 1, y: null, z: 2 });
    expect(s.world.revealed).toEqual(['brood_mother', 'elder', 'leviathan', 'wyrm', 'queen']);
    expect(s.spawn).toBeNull();
  });

  it('v2: keeps caches, food, stats; the mother stays beaten; the map resets', () => {
    const v2 = {
      ...v1,
      version: 2,
      player: { x: 1, y: 2, z: 2 },
      progress: { inventory: { ferrite: 4 }, tools: ['multitool', 'ferrite_drill'], equipped: 'ferrite_drill', o2Tanks: 1 },
      pieces: [{ kind: 'wall', x: 1, z: 2, rot: 1, hp: 20, y: 2.8 }],
      bossesDefeated: ['brood_mother'],
      caches: [{ id: 1, x: 5, z: 6, inventory: { ferrite: 2 } }],
      foods: [{ item: 'ration', remaining: 120 }],
      explored: 'AAAA',
      stats: { deaths: 1, kills: 4, crafted: 2 },
    };
    const s = parseSave(JSON.stringify(v2));
    expect(s.progress.gear.map((g) => g.id)).toEqual(['multitool', 'mandible_pick']);
    expect(s.pieces[0]).toEqual({ kind: 'wall', x: 1, z: 2, rot: 1, hp: 200, y: null });
    expect(s.bossesDefeated).toEqual(['brood_mother']);
    expect(s.caches[0].gear).toEqual([]);
    expect(s.foods).toEqual([{ item: 'ration', remaining: 120 }]);
    expect(s.explored).toBe('');
    expect(s.stats.kills).toBe(4);
  });
});
