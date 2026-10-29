import { describe, expect, it } from 'vitest';
import { BadMessage, MAX_GUEST_MESSAGE, parseGuestMessage, parseHostMessage, type GuestMessage, type HostMessage } from './protocol';

const guest = (m: unknown) => parseGuestMessage(JSON.stringify(m));
const rejects = (m: unknown, reason: RegExp) => {
  expect(() => guest(m)).toThrow(BadMessage);
  expect(() => guest(m)).toThrow(reason);
};

describe('guest messages', () => {
  it('round-trip every kind', () => {
    const msgs: GuestMessage[] = [
      { t: 'hello', version: 1, name: 'Ada' },
      { t: 'pose', x: 1, y: 2, z: 3, facing: 0.5, clip: 'run', alive: true },
      { t: 'place', piece: { kind: 'wall', x: 4, z: -6, rot: 1 }, y: 0.15 },
      { t: 'dismantle', piece: { kind: 'floor', x: 4, z: -6, rot: 0 }, y: -0.05 },
      { t: 'deplete', node: 12 },
      { t: 'hit', enemy: 7, damage: { slash: 12, frost: 3 }, stagger: 1 },
      { t: 'door', piece: { kind: 'door', x: 2, z: 3, rot: 1 }, y: 0.15, open: true },
      { t: 'brush', mode: 'dig', x: 10, z: -4, target: 2.5 },
      { t: 'drive', rover: 0, x: 5, z: 6, heading: 0.3 },
      { t: 'chest', site: 12, room: 3 },
      { t: 'state', piece: { kind: 'chest', x: 2, z: 3, rot: 0 }, y: 0.15, base: 123, state: { kind: 'chest', inventory: { regolith: 5 } } },
    ];
    for (const m of msgs) expect(guest(m)).toEqual(m);
  });

  it('reject hostile and malformed ones with the reason', () => {
    expect(() => parseGuestMessage('{oops')).toThrow(/not JSON/);
    expect(() => parseGuestMessage('x'.repeat(MAX_GUEST_MESSAGE + 1))).toThrow(/at most/);
    rejects([1, 2], /message should be an object/);
    rejects({ t: 'nuke' }, /t should be/);
    rejects({ t: 'hello', version: 1, name: '' }, /name should be/);
    rejects({ t: 'hello', version: 1, name: 'a\u0007b' }, /name should be/);
    rejects({ t: 'hello', version: 1, name: 'x'.repeat(25) }, /name should be/);
    rejects({ t: 'pose', x: Infinity, y: 0, z: 0, facing: 0, clip: 'idle', alive: true }, /x should be/);
    rejects({ t: 'pose', x: 1e12, y: 0, z: 0, facing: 0, clip: 'idle', alive: true }, /x should be/);
    rejects({ t: 'pose', x: 0, y: 0, z: 0, facing: 0, clip: 'moonwalk', alive: true }, /clip should be/);
    rejects({ t: 'place', piece: { kind: 'death_star', x: 0, z: 0, rot: 0 }, y: 0 }, /piece.kind should be a known piece/);
    rejects({ t: 'place', piece: { kind: 'wall', x: 0, z: 0, rot: 5 }, y: 0 }, /piece.rot/);
    rejects({ t: 'deplete', node: -1 }, /node should be/);
    rejects({ t: 'brush', mode: 'nuke', x: 0, z: 0, target: 0 }, /mode should be/);
    rejects({ t: 'state', piece: { kind: 'chest', x: 0, z: 0, rot: 0 }, y: 0, base: 1, state: { kind: 'smelter' } }, /state/);
    rejects({ t: 'state', piece: { kind: 'chest', x: 0, z: 0, rot: 0 }, y: 0, base: 1, state: { kind: 'chest', inventory: { gold_bars: 5 } } }, /state/);
    rejects({ t: 'door', piece: { kind: 'door', x: 0, z: 0, rot: 0 }, y: 0, open: 'yes' }, /open should be/);
    rejects({ t: 'deplete', node: 1.5 }, /node should be/);
    rejects({ t: 'hit', enemy: 1, damage: { slash: -5 }, stagger: 1 }, /not negative/);
    rejects({ t: 'hit', enemy: 1, damage: { slash: 1e9 }, stagger: 1 }, /damage.slash/);
    rejects({ t: 'hit', enemy: 1, damage: { laser: 5 }, stagger: 1 }, /damage.laser should be one of/);
    // A JSON "__proto__" key is an own property, not a prototype: it's just an unknown damage type.
    expect(() => parseGuestMessage('{"t":"hit","enemy":1,"damage":{"__proto__":5},"stagger":1}')).toThrow(/damage.__proto__ should be one of/);
  });
});

describe('host messages', () => {
  it('round-trip every kind', () => {
    const msgs: HostMessage[] = [
      { t: 'welcome', id: 2, world: '{"version":9}', at: { x: 1, y: 2, z: 3 } },
      { t: 'refuse', reason: 'The world is full (5 of 5 players).' },
      {
        t: 'snap', time: 400, weather: 'clear',
        players: [{ id: 0, name: 'Host', x: 0, y: 1, z: 2, facing: 1, clip: 'idle', alive: true }],
        creatures: [{ id: 9, kind: 'skitter', x: 5, y: 0, z: 5, rot: 1, hp: 10, maxHp: 20, moving: true }],
        died: [4],
        apexes: ['elder'],
        rovers: [{ x: 3, z: 4, heading: 1, driver: -1 }, { x: 5, z: 4, heading: 0, driver: 2 }],
      },
      { t: 'door', piece: { kind: 'door', x: 2, z: 3, rot: 1 }, y: 0.15, open: false },
      { t: 'brush', mode: 'pave', x: 1, z: 2, target: 0, yours: true },
      { t: 'built', piece: { kind: 'wall', x: 2, z: 2, rot: 0 }, y: 0.15, hp: 300, yours: true },
      { t: 'removed', piece: { kind: 'wall', x: 2, z: 2, rot: 0 }, y: 0.15, yours: false },
      { t: 'node', node: 3, respawnAt: 900 },
      { t: 'node', node: 3, respawnAt: null },
      { t: 'kill', enemy: 9, drops: [['hide', 2]] },
      { t: 'hurt', damage: { blunt: 8 }, by: 'Brute' },
      { t: 'poison', seconds: 3 },
      { t: 'left', id: 3 },
    ];
    for (const m of msgs) expect(parseHostMessage(JSON.stringify(m))).toEqual(m);
  });

  it('fail loudly on a broken host', () => {
    expect(() => parseHostMessage(JSON.stringify({ t: 'snap', time: 1, weather: 'clear', players: 'x', creatures: [], died: [], apexes: [], rovers: [] }))).toThrow(/players should be a list/);
    expect(() => parseHostMessage(JSON.stringify({ t: 'welcome', id: 9, world: '{}', at: { x: 0, y: 0, z: 0 } }))).toThrow(/id should be/);
  });
});
