import { describe, expect, it } from 'vitest';
import { addPilot, joinWorld, keepCharacter, switchPilot, parseSave, renameKeys, SALVAGE_SPOT, SAVE_VERSION } from './save';
import { decodeExplored, EXPLORE_CELL, EXPLORE_SIZE } from './explore';
import { decodeEdits, deltaAt } from './terraform';
import { GRID_HALF } from './terrain';
import good from './save.test.fixture';

const bad = (patch: object) => JSON.stringify({ ...good, ...patch });
const badProgress = (patch: object) => bad({ progress: { ...good.progress, ...patch } });

describe('save v5', () => {
  it('round-trips', () => {
    expect(parseSave(JSON.stringify(good))).toEqual(good);
  });

  it('reads hover sleds from before the rover as empty rovers, and caps rover cargo', () => {
    const sled = { kind: 'sled', x: 0, z: 0, rot: 0, hp: 300, y: 0, state: { kind: 'sled', heading: 0 } };
    expect(parseSave(bad({ pieces: [sled] })).pieces[0].state).toEqual({ kind: 'sled', heading: 0, cargo: {} });
    const full = { ...sled, state: { kind: 'sled', heading: 0, cargo: { ferrite: 1, regolith: 1, biomass: 1, flint: 1, hide: 1 } } };
    expect(() => parseSave(bad({ pieces: [full] }))).toThrow(/cargo/);
  });

  it('swaps retired weapons for their replacements', () => {
    const s = parseSave(JSON.stringify({ ...good, version: 8, explored: '', progress: { ...good.progress, gear: [...good.progress.gear, { uid: 3, id: 'duralloy_knife', quality: 2, durability: 1 }], nextUid: 4 } }));
    expect(s.progress.gear[2]).toMatchObject({ uid: 3, id: 'duralloy_blade', quality: 1 });
  });

  it('rejects bad terrain edits and power states', () => {
    expect(() => parseSave(bad({ pieces: [{ kind: 'battery', x: 0, z: 0, rot: 0, hp: 5, y: 0, state: { kind: 'battery', charge: 99999 } }] }))).toThrow(/state\.charge/);
    expect(() => parseSave(bad({ world: { ...good.world, dungeonChests: ['x'] } }))).toThrow(/dungeonChests/);
    expect(() => parseSave(bad({ terrain: { d: [1, 2, 3], p: [] } }))).toThrow(/pairs/);
    expect(() => parseSave(bad({ terrain: { d: [], p: [-1] } }))).toThrow(/paved key/);
  });

  it('rejects tampered data with a pointed message', () => {
    expect(() => parseSave(bad({ version: 99 }))).toThrow(/version/);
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

describe('landing on a new world (saves before v5)', () => {
  const v4 = {
    ...good,
    version: 4,
    pieces: [
      { kind: 'wall', x: 1, z: 2, rot: 1, hp: 150, y: 2.8 },
      { kind: 'torch', x: 2, z: 2, rot: 0, hp: 40, y: 0 },
      { kind: 'smelter', x: 5, z: 5, rot: 0, hp: 200, y: 0, state: { kind: 'smelter', queue: ['ferrite', 'argentite_ore'], fuel: 3, timer: 2, output: { ferrite_bar: 1 } } },
      { kind: 'heater', x: 6, z: 5, rot: 0, hp: 120, y: 0, state: { kind: 'heater', fuel: 4, burn: 10 } },
      { kind: 'chest', x: 7, z: 5, rot: 0, hp: 100, y: 0, state: { kind: 'chest', inventory: { biomass: 9 } } },
    ],
    statuses: { rested: 300 },
  };

  it('keeps the character, resets the world, and refunds the old base and caches into one salvage crate', () => {
    const s = parseSave(JSON.stringify(v4));
    expect(s.version).toBe(SAVE_VERSION);
    expect(s.seed).not.toBe(v4.seed);
    expect(s.progress.inventory).toEqual(good.progress.inventory);
    expect(s.progress.equipped).toEqual(good.progress.equipped);
    expect(s.skills.blades).toBe(12.5);
    expect(s.stats).toEqual(good.stats);
    expect(s.pieces).toEqual([]);
    expect(s.bossesDefeated).toEqual([]);
    expect(s.world.revealed).toEqual([]);
    expect(s.spawn).toBeNull();
    expect(s.statuses).toEqual({});
    expect(s.caches).toHaveLength(1);
    const [crate] = s.caches;
    expect({ x: crate.x, z: crate.z }).toEqual(SALVAGE_SPOT);
    // Wall (3 regolith, 1 biomass) + torch (1 sporewood, 1 resin) + smelter (12 regolith, 3 resin) + its queue,
    // sporewood fuel and output + heater (4 regolith, 2 flint) and its biomass + chest (4 regolith, 2 biomass)
    // and its contents + the old death cache's ferrite.
    expect(crate.inventory).toEqual({
      regolith: 3 + 12 + 4 + 4, biomass: 1 + 4 + 2 + 9, sporewood: 1 + 3, resin: 1 + 3, flint: 2,
      ferrite: 1 + 2, argentite_ore: 1, ferrite_bar: 1,
    });
    // The cache's club comes along with a uid after the carried gear.
    expect(crate.gear).toEqual([{ uid: 3, id: 'shard_club', quality: 1, durability: 10 }]);
    expect(s.progress.nextUid).toBe(4);
  });

  it('rejects unknown pieces even on the way out', () => {
    expect(() => parseSave(JSON.stringify({ ...v4, pieces: [{ kind: 'castle', x: 0, z: 0, rot: 0 }] }))).toThrow(/pieces\[0\]\.kind/);
  });

  const v1 = {
    version: 1,
    seed: 7,
    player: { x: 1, z: 2 },
    progress: { inventory: { regolith: 3, hive_core: 1 }, tools: ['multitool', 'crystal_lance'], equipped: 'crystal_lance', o2Tanks: 0 },
    pieces: [{ kind: 'generator', x: 11, z: 13, rot: 0 }],
    time: 500,
    queenDefeated: true,
  };

  it('v1: tools become gear; the base comes back as salvage', () => {
    const s = parseSave(JSON.stringify(v1));
    expect(s.progress.gear.map((g) => g.id)).toEqual(['multitool', 'crystal_lance']);
    expect(s.progress.equipped).toEqual({ hand: 2 });
    expect(s.progress.inventory).toEqual({ regolith: 3, hive_core: 1 });
    expect(s.caches[0].inventory).toEqual({ regolith: 6, chitin: 4, biomass: 6 });
    expect(s.player).toEqual({ x: 0, y: null, z: 8 });
  });

  it('v2: keeps stats and cache contents', () => {
    const v2 = {
      ...v1,
      version: 2,
      progress: { inventory: { ferrite: 4 }, tools: ['multitool', 'ferrite_drill'], equipped: 'ferrite_drill', o2Tanks: 1 },
      pieces: [],
      caches: [{ id: 1, x: 5, z: 6, inventory: { ferrite: 2 } }],
      stats: { deaths: 1, kills: 4, crafted: 2 },
    };
    const s = parseSave(JSON.stringify(v2));
    expect(s.progress.gear.map((g) => g.id)).toEqual(['multitool', 'mandible_pick']);
    expect(s.caches[0].inventory).toEqual({ ferrite: 2 });
    expect(s.stats.kills).toBe(4);
  });
});

describe('renameKeys', () => {
  it('moves old keys to new ones without overwriting', () => {
    const m = new Map([['old.a', 'A'], ['old.b', 'B'], ['new.b', 'kept']]);
    const storage = { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v), removeItem: (k: string) => void m.delete(k) };
    renameKeys(storage, [['old.a', 'new.a'], ['old.b', 'new.b'], ['old.c', 'new.c']]);
    expect(Object.fromEntries(m)).toEqual({ 'new.a': 'A', 'old.b': 'B', 'new.b': 'kept' });
  });
});

describe('save v9', () => {
  it('turns brews into what they made, refunds fermenters, flattens line gear and keeps the most filling meal', () => {
    const v8 = {
      ...good,
      version: 8, explored: '',
      progress: { ...good.progress, inventory: { regolith: 3, healing_tonic: 2, base_vigor: 1, medkit: 1 }, gear: [good.progress.gear[0], { ...good.progress.gear[1], quality: 3, durability: 450 }] },
      pieces: [
        ...good.pieces,
        { kind: 'fermenter', x: 0, z: 9, rot: 0, hp: 150, y: 0, state: { kind: 'fermenter', queue: ['base_antitox'], fuel: 0, timer: 10, output: { greater_tonic: 1 } } },
        { kind: 'chest', x: 1, z: 9, rot: 0, hp: 100, y: 0, state: { kind: 'chest', inventory: { base_frost: 2 } } },
      ],
      foods: [{ item: 'glowberry', remaining: 50 }, { item: 'ration', remaining: 100 }, { item: 'charred_meat', remaining: 60 }],
    };
    const s = parseSave(JSON.stringify(v8));
    expect(s.version).toBe(SAVE_VERSION);
    expect(s.pieces.some((p) => (p.kind as string) === 'fermenter')).toBe(false);
    expect(s.pieces.find((p) => p.x === 1 && p.z === 9)?.state).toEqual({ kind: 'chest', inventory: { frost_ward: 6 } });
    expect(s.progress.inventory).toEqual({ regolith: 3, medkit: 1 + 2 + 2, vigor_tonic: 3, antitox: 3, sporewood: 8, resin: 4, ferrite_bar: 2 });
    expect(s.progress.gear[1]).toMatchObject({ id: 'hide_vest', quality: 1, durability: 200 });
    expect(s.foods).toEqual([{ item: 'ration', remaining: 100 }]);
  });
});


describe('co-op characters', () => {
  it('a guest brings their character into the host world and takes only it home', () => {
    const host = parseSave(JSON.stringify(good));
    const mine = { ...parseSave(JSON.stringify(good)), seed: 777, time: 5, stats: { ...host.stats, kills: 3 } };
    const joined = joinWorld(host, mine, { x: 4, y: 1, z: -2 });
    expect(joined.seed).toBe(host.seed);
    expect(joined.pieces).toBe(host.pieces);
    expect(joined.stats.kills).toBe(3);
    expect(joined.player).toEqual({ x: 4, y: 1, z: -2 });
    expect(joined.spawn).toBeNull();
    // Played a while: the character changed; the guest's own world must not.
    const played = { ...joined, stats: { ...joined.stats, kills: 10 }, pieces: [], time: 9999 };
    const home = keepCharacter(mine, played);
    expect(home.stats.kills).toBe(10);
    expect(home.seed).toBe(777);
    expect(home.time).toBe(5);
    expect(home.pieces).toBe(mine.pieces);
    expect(parseSave(JSON.stringify(home))).toEqual(home);
  });
});

describe('pilots', () => {
  it('a world keeps up to three pilots and switches between them', () => {
    const world = parseSave(JSON.stringify(good));
    const fresh = { ...world, progress: { ...world.progress, inventory: {} }, stats: { deaths: 0, kills: 0, crafted: 0 }, player: { x: 0, y: null, z: 5 } };
    const two = addPilot(world, 'Rho', fresh);
    expect(two.pilot).toBe('Rho');
    expect(two.stats.kills).toBe(0);
    expect(two.bench.map((b) => b.name)).toEqual(['Vega']);
    expect(two.bench[0].stats.kills).toBe(4);
    expect(two.pieces).toBe(world.pieces);
    const three = addPilot(two, 'Sol', fresh);
    expect(() => addPilot(three, 'Too many', fresh)).toThrow(/already has 3 pilots/);
    // Back to Vega: Sol goes on the bench, and Vega's character is as she left it.
    const back = switchPilot(three, 0);
    expect(back.pilot).toBe('Vega');
    expect(back.stats.kills).toBe(4);
    expect(back.bench.map((b) => b.name)).toEqual(['Sol', 'Rho']);
    // The bench survives a save, checked like the rest of it.
    expect(parseSave(JSON.stringify(back))).toEqual(back);
    expect(() => parseSave(JSON.stringify({ ...back, bench: [{ ...back.bench[0], skills: 'lots' }] }))).toThrow(/bench\[0\]/);
  });

  it('reads saves from before pilots as one unnamed pilot', () => {
    const { pilot: _p, bench: _b, ...old } = good;
    const s = parseSave(JSON.stringify(old));
    expect(s.pilot).toBe('Pilot');
    expect(s.bench).toEqual([]);
  });
});

describe('save v9 to v10', () => {
  it('moves classic terrain edits and the explored map onto the wide grids, on the same ground', () => {
    // Classic grid: 865 vertices a row from 460 m out, 920/864 m apart; this one is at about (1.6, 3.2).
    const step = 920 / 864;
    const key = 435 * 865 + 433;
    const classicMap = btoa(Array.from({ length: 115 * 115 }, (_, k) => String.fromCharCode(k === 57 * 115 + 57 ? 1 : 0)).join(''));
    const s = parseSave(JSON.stringify({ ...good, version: 9, explored: classicMap, terrain: { d: [key, 20], p: [key] } }));
    expect(s.version).toBe(SAVE_VERSION);
    const edits = decodeEdits(s.terrain);
    const x = -460 + 433 * step;
    const z = -460 + 435 * step;
    expect(deltaAt(edits, x, z)).toBeCloseTo(1);
    expect(deltaAt(edits, x + 3 * step, z)).toBe(0);
    // The centre cell of the classic map (around the crash site) is seen on the new map too.
    const grid = decodeExplored(s.explored);
    const at = (wx: number, wz: number) => grid[Math.floor((wz + GRID_HALF) / EXPLORE_CELL) * EXPLORE_SIZE + Math.floor((wx + GRID_HALF) / EXPLORE_CELL)];
    expect(at(0, 0)).toBe(1);
    expect(at(40, 40)).toBe(0);
  });
});
