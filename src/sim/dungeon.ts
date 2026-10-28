// Dungeons: seeded room-grid layouts, what guards and loot each kind holds, and where interiors live. Pure.
import type { CreatureKind } from './creatures';
import type { Inventory, Item } from './items';
import { mulberry32 } from './rng';
import type { Biome } from './terrain';

export type DungeonKind = 'crypt' | 'drowned' | 'icecave' | 'hive';
export const DUNGEON_KINDS: DungeonKind[] = ['crypt', 'drowned', 'icecave', 'hive'];

export type TrapKind = 'spores' | 'acid' | 'spikes';

export interface DungeonDef {
  name: string;
  biome: Biome;
  /** Room count range. */
  rooms: [number, number];
  guards: CreatureKind[];
  miniboss: CreatureKind;
  trap: TrapKind;
  /** Chest loot: item, min, max; three rolls per chest. */
  chest: [Item, number, number][];
  /** Guaranteed in the reward room's chest. */
  reward: Inventory;
  /** Mineable salvage heaps in halls. */
  salvage: boolean;
}

export const DUNGEONS: Record<DungeonKind, DungeonDef> = {
  crypt: {
    name: 'Overgrown Wreck', biome: 'forest', rooms: [8, 11], guards: ['sporeling', 'stalker'], miniboss: 'warden', trap: 'spores', salvage: false,
    chest: [['resin', 3, 6], ['ancient_spore', 1, 1], ['stannite', 2, 4], ['ferrite', 2, 4], ['medkit', 1, 2], ['data_chip', 3, 6], ['relic', 1, 2]],
    reward: { ancient_spore: 2, data_chip: 10 },
  },
  drowned: {
    name: 'Relay Vault', biome: 'marsh', rooms: [9, 12], guards: ['husk', 'blob'], miniboss: 'sentinel', trap: 'acid', salvage: true,
    chest: [['fossil_bone', 1, 3], ['salvage', 2, 4], ['ironite_bolt', 5, 10], ['ooze', 2, 4], ['data_chip', 4, 8], ['relic', 1, 2]],
    reward: { fossil_bone: 3, salvage: 4, data_chip: 15 },
  },
  icecave: {
    name: 'Buried Habitat', biome: 'frost', rooms: [9, 12], guards: ['ice_stalker'], miniboss: 'matriarch', trap: 'spikes', salvage: false,
    chest: [['obsidian', 2, 4], ['frost_pelt', 1, 3], ['frost_meat', 2, 3], ['o2_canister', 1, 1], ['data_chip', 5, 10], ['void_pearl', 1, 1]],
    reward: { wyrm_egg: 1, frost_pelt: 3, data_chip: 20, void_pearl: 1 },
  },
  hive: {
    name: 'Hive Tunnel', biome: 'wastes', rooms: [10, 13], guards: ['skitter', 'shardback'], miniboss: 'tyrant', trap: 'spores', salvage: false,
    chest: [['crystal', 1, 3], ['shardback_plate', 1, 2], ['shard_totem', 1, 1], ['chitin', 4, 8], ['data_chip', 6, 12], ['void_pearl', 1, 2]],
    reward: { shard_totem: 2, crystal: 3, data_chip: 25, void_pearl: 2 },
  },
};

/** Side of one room cell in metres. */
export const ROOM_SIZE = 12;
/** Rooms grow on a grid this many cells wide. */
export const DUNGEON_GRID = 6;
export const DOOR_WIDTH = 3;

export type Dir = 'n' | 'e' | 's' | 'w';
export const DIRS: Record<Dir, [number, number]> = { n: [0, -1], e: [1, 0], s: [0, 1], w: [-1, 0] };
const OPPOSITE: Record<Dir, Dir> = { n: 's', e: 'w', s: 'n', w: 'e' };

export type RoomType = 'entrance' | 'hall' | 'corridor' | 'treasure' | 'reward';

export interface Room {
  gx: number;
  gz: number;
  type: RoomType;
  doors: Record<Dir, boolean>;
  /** Steps from the entrance. */
  depth: number;
  guards: CreatureKind[];
  trap: boolean;
  chest: boolean;
  salvage: boolean;
}

export interface Layout {
  kind: DungeonKind;
  rooms: Room[];
  entrance: number;
  reward: number;
}

const noDoors = (): Record<Dir, boolean> => ({ n: false, e: false, s: false, w: false });

/** Deterministic layout for one dungeon: a random tree of rooms plus a loop or two. */
export function generateLayout(kind: DungeonKind, seed: number): Layout {
  const def = DUNGEONS[kind];
  const rand = mulberry32(seed * 9973 + 17);
  const target = def.rooms[0] + Math.floor(rand() * (def.rooms[1] - def.rooms[0] + 1));
  const at = new Map<string, number>();
  const key = (x: number, z: number) => `${x},${z}`;
  const rooms: Room[] = [];
  const addRoom = (gx: number, gz: number) => {
    at.set(key(gx, gz), rooms.length);
    rooms.push({ gx, gz, type: 'hall', doors: noDoors(), depth: 0, guards: [], trap: false, chest: false, salvage: false });
    return rooms.length - 1;
  };
  const connect = (a: number, d: Dir, b: number) => {
    rooms[a].doors[d] = true;
    rooms[b].doors[OPPOSITE[d]] = true;
  };
  // Entrance on the south edge, so the way in is always "down the stairs, then north".
  const entrance = addRoom(Math.floor(DUNGEON_GRID / 2), DUNGEON_GRID - 1);
  const dirs = Object.keys(DIRS) as Dir[];
  for (let guard = 0; rooms.length < target && guard < 5000; guard++) {
    // Favour growing from recent rooms: long winding paths rather than a blob.
    const from = rooms.length - 1 - Math.floor(Math.pow(rand(), 2) * rooms.length);
    const d = dirs[Math.floor(rand() * 4)];
    const [dx, dz] = DIRS[d];
    const gx = rooms[from].gx + dx;
    const gz = rooms[from].gz + dz;
    if (gx < 0 || gz < 0 || gx >= DUNGEON_GRID || gz >= DUNGEON_GRID || at.has(key(gx, gz))) continue;
    connect(from, d, addRoom(gx, gz));
  }
  if (rooms.length < target) throw new Error(`Dungeon ${kind} seed ${seed}: grew only ${rooms.length} of ${target} rooms`);
  // One or two loops so not every fight is a dead end.
  const loops = 1 + Math.floor(rand() * 2);
  for (let i = 0, made = 0; i < 40 && made < loops; i++) {
    const a = Math.floor(rand() * rooms.length);
    const d = dirs[Math.floor(rand() * 4)];
    const b = at.get(key(rooms[a].gx + DIRS[d][0], rooms[a].gz + DIRS[d][1]));
    if (b === undefined || rooms[a].doors[d] || a === entrance || b === entrance) continue;
    connect(a, d, b);
    made++;
  }
  // Depth by breadth-first search; the deepest room holds the miniboss.
  const queue = [entrance];
  const seen = new Set([entrance]);
  while (queue.length) {
    const r = queue.shift() as number;
    for (const d of dirs) {
      if (!rooms[r].doors[d]) continue;
      const n = at.get(key(rooms[r].gx + DIRS[d][0], rooms[r].gz + DIRS[d][1])) as number;
      if (seen.has(n)) continue;
      seen.add(n);
      rooms[n].depth = rooms[r].depth + 1;
      queue.push(n);
    }
  }
  const reward = rooms.reduce((best, r, i) => (r.depth > rooms[best].depth ? i : best), entrance);
  const doorCount = (r: Room) => dirs.filter((d) => r.doors[d]).length;
  const pick = () => def.guards[Math.floor(rand() * def.guards.length)];
  rooms.forEach((r, i) => {
    if (i === entrance) r.type = 'entrance';
    else if (i === reward) r.type = 'reward';
    else if (doorCount(r) === 1) r.type = 'treasure';
    else r.type = rand() < 0.4 ? 'corridor' : 'hall';
    switch (r.type) {
      case 'reward':
        r.guards = [def.miniboss, pick(), pick()];
        r.chest = true;
        break;
      case 'treasure':
        r.guards = [pick()];
        r.chest = true;
        break;
      case 'hall':
        r.guards = Array.from({ length: 2 + Math.floor(rand() * 2) }, pick);
        r.trap = rand() < 0.3;
        r.salvage = def.salvage;
        break;
      case 'corridor':
        r.guards = rand() < 0.5 ? [pick()] : [];
        r.trap = true;
        break;
      case 'entrance':
        break;
    }
  });
  return { kind, rooms, entrance, reward };
}

/** Rooms you can reach from the entrance by walking through doors. */
export function reachableRooms(layout: Layout): Set<number> {
  const index = new Map(layout.rooms.map((r, i) => [`${r.gx},${r.gz}`, i]));
  const seen = new Set([layout.entrance]);
  const queue = [layout.entrance];
  while (queue.length) {
    const r = layout.rooms[queue.shift() as number];
    for (const d of Object.keys(DIRS) as Dir[]) {
      if (!r.doors[d]) continue;
      const n = index.get(`${r.gx + DIRS[d][0]},${r.gz + DIRS[d][1]}`);
      if (n === undefined) throw new Error(`Door ${d} of room ${r.gx},${r.gz} leads nowhere`);
      if (!seen.has(n)) {
        seen.add(n);
        queue.push(n);
      }
    }
  }
  return seen;
}

/** What one chest holds. Deterministic per dungeon seed and room. */
export function chestLoot(kind: DungeonKind, seed: number, room: number, isReward: boolean): Inventory {
  const def = DUNGEONS[kind];
  const rand = mulberry32(seed * 7919 + room * 104729 + 5);
  const inv: Inventory = isReward ? { ...def.reward } : {};
  for (let i = 0; i < 3; i++) {
    const [item, lo, hi] = def.chest[Math.floor(rand() * def.chest.length)];
    inv[item] = (inv[item] ?? 0) + lo + Math.floor(rand() * (hi - lo + 1));
  }
  return inv;
}

// ---------- pocket space ----------

/** Dungeon interiors are built far outside the map, one slot per entrance, all with their floor at y = 0. */
export const POCKET_X = 3000;
const POCKET_SLOT = (DUNGEON_GRID + 2) * ROOM_SIZE;
const POCKET_COLUMNS = 8;

export function pocketOrigin(slot: number): { x: number; z: number } {
  return { x: POCKET_X + (slot % POCKET_COLUMNS) * POCKET_SLOT, z: Math.floor(slot / POCKET_COLUMNS) * POCKET_SLOT };
}

export function inPocket(x: number): boolean {
  return x >= POCKET_X - ROOM_SIZE;
}

/** Centre of a room in world coordinates. */
export function roomCentre(origin: { x: number; z: number }, room: Room): { x: number; z: number } {
  return { x: origin.x + (room.gx + 0.5) * ROOM_SIZE, z: origin.z + (room.gz + 0.5) * ROOM_SIZE };
}

export const WALL_THICKNESS = 0.6;
export const WALL_HEIGHT_DUNGEON = 4.5;

/** Axis-aligned wall box in world coordinates: centre and half extents. */
export interface WallBox {
  x: number;
  z: number;
  hx: number;
  hz: number;
}

/**
 * Every room is walled on all four sides just inside its cell, with a centred gap where it has a door.
 * Neighbouring rooms' walls stand back to back, so their door gaps line up.
 */
export function dungeonWalls(layout: Layout, origin: { x: number; z: number }): WallBox[] {
  const out: WallBox[] = [];
  const half = ROOM_SIZE / 2;
  const t = WALL_THICKNESS / 2;
  const side = (half * 2 - DOOR_WIDTH) / 2;
  for (const r of layout.rooms) {
    const c = roomCentre(origin, r);
    for (const d of Object.keys(DIRS) as Dir[]) {
      const [dx, dz] = DIRS[d];
      const along = dx === 0;
      const wx = c.x + dx * (half - t);
      const wz = c.z + dz * (half - t);
      if (!r.doors[d]) {
        out.push(along ? { x: wx, z: wz, hx: half, hz: t } : { x: wx, z: wz, hx: t, hz: half });
        continue;
      }
      for (const s of [-1, 1]) {
        const off = s * (DOOR_WIDTH / 2 + side / 2);
        out.push(along ? { x: wx + off, z: wz, hx: side / 2, hz: t } : { x: wx, z: wz + off, hx: t, hz: side / 2 });
      }
    }
  }
  return out;
}

/** Fixed spots inside a room, as offsets from its centre, so chests, heaps and guards never overlap. */
const CHEST_SPOT = { x: 0, z: -3.5 };
const SALVAGE_SPOTS = [{ x: -3.5, z: 3 }, { x: 3.5, z: 3 }];
const GUARD_SPOTS = [{ x: 2.5, z: 0 }, { x: -2.5, z: 0.5 }, { x: 0, z: 2.5 }, { x: 0.5, z: -1.5 }];

const at = (c: { x: number; z: number }, o: { x: number; z: number }) => ({ x: c.x + o.x, z: c.z + o.z });

export function chestSpot(origin: { x: number; z: number }, room: Room): { x: number; z: number } {
  return at(roomCentre(origin, room), CHEST_SPOT);
}

export function salvageSpots(origin: { x: number; z: number }, room: Room): { x: number; z: number }[] {
  return room.salvage ? SALVAGE_SPOTS.map((o) => at(roomCentre(origin, room), o)) : [];
}

export function guardSpots(origin: { x: number; z: number }, room: Room): { x: number; z: number }[] {
  return room.guards.map((_, i) => at(roomCentre(origin, room), GUARD_SPOTS[i % GUARD_SPOTS.length]));
}

/** Where the way out stands: against the entrance room's south wall. */
export function exitSpot(origin: { x: number; z: number }, layout: Layout): { x: number; z: number } {
  return at(roomCentre(origin, layout.rooms[layout.entrance]), { x: 0, z: ROOM_SIZE / 2 - 1.6 });
}

/** The room a point stands in, or -1 outside every room. */
export function roomAt(layout: Layout, origin: { x: number; z: number }, x: number, z: number): number {
  const gx = Math.floor((x - origin.x) / ROOM_SIZE);
  const gz = Math.floor((z - origin.z) / ROOM_SIZE);
  return layout.rooms.findIndex((r) => r.gx === gx && r.gz === gz);
}
