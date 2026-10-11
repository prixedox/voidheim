import { describe, expect, it } from 'vitest';
import { chestLoot, DIRS, DUNGEON_GRID, DUNGEON_KINDS, DUNGEONS, generateLayout, inPocket, pocketOrigin, reachableRooms, ROOM_SIZE, type Dir } from './dungeon';
import { CREATURES } from './creatures';
import { ITEMS } from './items';
import { WORLD_HALF } from './terrain';

describe('dungeon layouts', () => {
  it('every room is reachable, doors pair up, and the reward room is the deepest — 50 seeds per kind', () => {
    for (const kind of DUNGEON_KINDS) {
      for (let seed = 1; seed <= 50; seed++) {
        const l = generateLayout(kind, seed);
        const [lo, hi] = DUNGEONS[kind].rooms;
        expect(l.rooms.length).toBeGreaterThanOrEqual(lo);
        expect(l.rooms.length).toBeLessThanOrEqual(hi);
        expect(reachableRooms(l).size).toBe(l.rooms.length);
        const at = new Map(l.rooms.map((r, i) => [`${r.gx},${r.gz}`, i]));
        for (const r of l.rooms) {
          expect(r.gx >= 0 && r.gz >= 0 && r.gx < DUNGEON_GRID && r.gz < DUNGEON_GRID).toBe(true);
          for (const d of Object.keys(DIRS) as Dir[]) {
            if (!r.doors[d]) continue;
            const n = l.rooms[at.get(`${r.gx + DIRS[d][0]},${r.gz + DIRS[d][1]}`) as number];
            const back = { n: 's', e: 'w', s: 'n', w: 'e' }[d] as Dir;
            expect(n.doors[back]).toBe(true);
          }
        }
        expect(Math.max(...l.rooms.map((r) => r.depth))).toBe(l.rooms[l.reward].depth);
        expect(l.rooms[l.reward].guards[0]).toBe(DUNGEONS[kind].miniboss);
        expect(l.rooms.filter((r) => r.chest).length).toBeGreaterThanOrEqual(1);
        expect(l.rooms[l.entrance].guards).toEqual([]);
      }
    }
  });

  it('is deterministic per seed', () => {
    expect(generateLayout('hive', 7)).toEqual(generateLayout('hive', 7));
    expect(generateLayout('hive', 7)).not.toEqual(generateLayout('hive', 8));
  });

  it('loot and guards are real items and creatures; the reward chest holds the guaranteed loot', () => {
    for (const kind of DUNGEON_KINDS) {
      const def = DUNGEONS[kind];
      for (const g of [...def.guards, def.miniboss]) expect(g in CREATURES).toBe(true);
      expect(CREATURES[def.miniboss].behaviour).toBe('miniboss');
      for (const [item] of def.chest) expect(item in ITEMS).toBe(true);
      const reward = chestLoot(kind, 3, 0, true);
      for (const [item, n] of Object.entries(def.reward)) expect(reward[item as keyof typeof reward]).toBeGreaterThanOrEqual(n as number);
    }
  });

  it('pocket space never overlaps the world or another dungeon', () => {
    const slots = Array.from({ length: 40 }, (_, i) => pocketOrigin(i));
    for (const o of slots) {
      expect(inPocket(o.x)).toBe(true);
      expect(o.x).toBeGreaterThan(WORLD_HALF + 1000);
    }
    const span = DUNGEON_GRID * ROOM_SIZE;
    for (let i = 0; i < slots.length; i++) for (let j = i + 1; j < slots.length; j++) {
      expect(Math.abs(slots[i].x - slots[j].x) >= span || Math.abs(slots[i].z - slots[j].z) >= span).toBe(true);
    }
    expect(inPocket(WORLD_HALF)).toBe(false);
  });
});

describe('dungeon geometry', () => {
  it('walls leave a door gap you can walk through, and chests, heaps and guards stand clear of walls', async () => {
    const { dungeonWalls, chestSpot, salvageSpots, guardSpots, exitSpot, roomAt } = await import('./dungeon');
    const inWall = (walls: ReturnType<typeof dungeonWalls>, x: number, z: number, r: number) =>
      walls.some((w) => Math.abs(x - w.x) < w.hx + r && Math.abs(z - w.z) < w.hz + r);
    for (const kind of DUNGEON_KINDS) {
      const l = generateLayout(kind, 11);
      const origin = pocketOrigin(2);
      const walls = dungeonWalls(l, origin);
      for (const r of l.rooms) {
        const c = { x: origin.x + (r.gx + 0.5) * ROOM_SIZE, z: origin.z + (r.gz + 0.5) * ROOM_SIZE };
        expect(inWall(walls, c.x, c.z, 0.5)).toBe(false);
        for (const d of Object.keys(DIRS) as Dir[]) {
          const edge = { x: c.x + DIRS[d][0] * ROOM_SIZE / 2, z: c.z + DIRS[d][1] * ROOM_SIZE / 2 };
          expect(inWall(walls, edge.x, edge.z, 0.45), `${kind} door ${d} of ${r.gx},${r.gz}`).toBe(!r.doors[d]);
        }
        const i = l.rooms.indexOf(r);
        for (const p of [chestSpot(origin, r), ...salvageSpots(origin, r), ...guardSpots(origin, r)]) {
          expect(inWall(walls, p.x, p.z, 1)).toBe(false);
          expect(roomAt(l, origin, p.x, p.z)).toBe(i);
        }
      }
      const exit = exitSpot(origin, l);
      expect(roomAt(l, origin, exit.x, exit.z)).toBe(l.entrance);
      expect(inWall(walls, exit.x, exit.z, 0.5)).toBe(false);
    }
  });
});
