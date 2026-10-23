import { describe, expect, it } from 'vitest';
import { drawEnergy, linkNetworks, PRIORITY, PYLON_REACH, solarOutput, stepPower, type PowerNode, type PowerSpec } from './power';
import { findRooms, roomAt, type HabPiece } from './habitat';
import { WALL_HEIGHT, type PieceKind } from './build';

const node = (x: number, spec: PowerSpec, extra: Partial<PowerNode> = {}): PowerNode => ({ x, z: 0, spec, supply: 0, demand: 0, charge: 0, ...extra });
const solar = (x: number, supply: number) => node(x, { role: 'source', output: 4 }, { supply });
const battery = (x: number, charge: number) => node(x, { role: 'battery', capacity: 1000 }, { charge });
const load = (x: number, demand: number, priority: number) => node(x, { role: 'consumer', demand, priority }, { demand });

describe('power networks', () => {
  it('link pieces within reach, and pylons bridge long gaps', () => {
    expect(linkNetworks([solar(0, 4), load(3, 1, 0), load(20, 1, 0)])).toEqual([0, 0, 1]);
    const bridged = [solar(0, 4), node(10, { role: 'pylon' }), load(10 + PYLON_REACH, 1, 0)];
    expect(new Set(linkNetworks(bridged)).size).toBe(1);
  });

  it('feed consumers, charge batteries with the surplus, and drain them at night', () => {
    const day = stepPower([solar(0, 4), battery(1, 0), load(2, 1, PRIORITY.lifeSupport)], 10);
    expect(day.powered[2]).toBe(true);
    expect(day.charge[1]).toBeCloseTo(30);
    expect(day.networks[0]).toMatchObject({ supply: 4, demand: 1, served: 1 });
    const night = stepPower([solar(0, 0), battery(1, 30), load(2, 1, PRIORITY.lifeSupport)], 10);
    expect(night.powered[2]).toBe(true);
    expect(night.charge[1]).toBeCloseTo(20);
  });

  it('brown out by priority: life support stays on, industry goes dark first', () => {
    const r = stepPower([solar(0, 3), load(1, 2, PRIORITY.lifeSupport), load(2, 3, PRIORITY.industry), load(3, 0.5, PRIORITY.comfort)], 1);
    expect(r.powered.slice(1)).toEqual([true, false, true]);
    expect(r.networks[0].served).toBeCloseTo(2.5);
  });

  it('solar follows daylight; a jump draws from the network\'s batteries or not at all', () => {
    expect(solarOutput(4, 0.5)).toBe(2);
    expect(solarOutput(4, -0.2)).toBe(0);
    const nodes = [battery(0, 100), battery(1, 300), load(2, 0.1, PRIORITY.comfort)];
    const ids = linkNetworks(nodes);
    const after = drawEnergy(nodes, ids, ids[2], 200);
    expect(after?.[0]).toBeCloseTo(50);
    expect(after?.[1]).toBeCloseTo(150);
    expect(drawEnergy(nodes, ids, ids[2], 401)).toBeNull();
  });
});

/** A rectangular room at ground level: floors, a roof on top, walls round the sides with `gap` edges left out. */
function hut(w: number, d: number, opts: { gap?: number; door?: PieceKind; doorOpen?: boolean; noRoof?: boolean } = {}): HabPiece[] {
  const pcs: HabPiece[] = [];
  const add = (kind: PieceKind, x: number, z: number, rot: number, y: number, open = false) => pcs.push({ piece: { kind, x, z, rot }, y, open });
  for (let i = 0; i < w; i++) {
    for (let j = 0; j < d; j++) {
      add('floor', 1 + i * 2, 1 + j * 2, 0, 0);
      if (!opts.noRoof) add('roof', 1 + i * 2, 1 + j * 2, 0, 0.2 + WALL_HEIGHT);
    }
  }
  const edges: [number, number, number][] = [];
  for (let i = 0; i < w; i++) edges.push([1 + i * 2, 0, 0], [1 + i * 2, d * 2, 0]);
  for (let j = 0; j < d; j++) edges.push([0, 1 + j * 2, 1], [w * 2, 1 + j * 2, 1]);
  edges.forEach(([x, z, rot], k) => {
    if (k === opts.gap) return;
    if (k === 0 && opts.door) return add(opts.door, x, z, rot, 0.2, opts.doorOpen);
    add('wall', x, z, rot, 0.2);
  });
  return pcs;
}

describe('sealed habitats', () => {
  it('a closed 2×2 hut with a roof is one sealed room you can stand in', () => {
    const rooms = findRooms(hut(2, 2));
    expect(rooms).toHaveLength(1);
    expect(rooms[0]).toMatchObject({ sealed: true, leak: null });
    expect(rooms[0].cells).toHaveLength(4);
    expect(roomAt(rooms, 2, 2, 0.2)).toBe(rooms[0]);
    expect(roomAt(rooms, 2, 2, 3)).toBeNull();
  });

  it('leaks through a missing wall, a missing roof, or an open door', () => {
    expect(findRooms(hut(2, 2, { gap: 3 }))[0].leak).toMatch(/open to the outside/);
    expect(findRooms(hut(2, 2, { noRoof: true }))[0].leak).toMatch(/No roof/);
    expect(findRooms(hut(2, 2, { door: 'door', doorOpen: false }))[0].sealed).toBe(true);
    expect(findRooms(hut(2, 2, { door: 'door', doorOpen: true }))[0].leak).toMatch(/door stands open/);
  });

  it('an airlock keeps the seal while it stands open; a half wall never seals', () => {
    expect(findRooms(hut(2, 2, { door: 'airlock', doorOpen: true }))[0].sealed).toBe(true);
    expect(findRooms(hut(1, 1, { door: 'half_wall' }))[0].sealed).toBe(false);
  });

  it('a wall between two huts splits them into two rooms', () => {
    const a = hut(1, 1);
    const b = hut(1, 1).map((h) => ({ ...h, piece: { ...h.piece, x: h.piece.x + 2 } }));
    // The huts share the wall at x = 2: drop b's copy.
    const both = [...a, ...b.filter((h) => !(h.piece.kind === 'wall' && h.piece.x === 2))];
    expect(findRooms(both).map((r) => r.sealed)).toEqual([true, true]);
  });
});
