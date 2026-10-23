import { describe, expect, it } from 'vitest';
import {
  applyHaul, DRILL_HOPPER, DRILL_SECONDS, drillYield, FAB_SECONDS, payFromCrates, planHaul, stepDrill, stepFabQueue,
  type DrillState, type FabQueueState, type Holder,
} from './automation';
import { newProcessor, type ChestState } from './stations';
import { parseSave } from './save';
import good from './save.test.fixture';

describe('drills', () => {
  it('tap boulders and veins up to tier 2, only while powered, until the hopper is full', () => {
    expect(drillYield('ferrite')).toBe('ferrite');
    expect(drillYield('rock')).toBe('regolith');
    expect(drillYield('crystal')).toBeNull();
    expect(drillYield('shroom')).toBeNull();
    const d: DrillState = { kind: 'drill', node: 'ferrite', hopper: {}, t: 0 };
    expect(stepDrill(d, 999, false)).toBe(d);
    expect(stepDrill(d, DRILL_SECONDS * 3 + 1, true).hopper).toEqual({ ferrite: 3 });
    expect(stepDrill(d, DRILL_SECONDS * 999, true).hopper).toEqual({ ferrite: DRILL_HOPPER });
  });
});

describe('fabricator queues', () => {
  it('pay from several crates in turn and wait while the crates can\'t pay', () => {
    expect(payFromCrates([{ flint: 2 }, { flint: 5, biomass: 4 }], { flint: 3, biomass: 2 })).toEqual([{}, { flint: 4, biomass: 2 }]);
    expect(payFromCrates([{ flint: 1 }], { flint: 3 })).toBeNull();
    const q: FabQueueState = { kind: 'fabqueue', queue: ['flint_bolt', 'flint_bolt'], t: 0, output: {} };
    const r = stepFabQueue(q, [{ biomass: 2, flint: 3 }, { biomass: 9, flint: 9 }], FAB_SECONDS * 2);
    expect(r.state.output).toEqual({ flint_bolt: 20 });
    expect(r.state.queue).toEqual([]);
    expect(r.crates).toEqual([{}, { biomass: 7, flint: 6 }]);
    const stuck = stepFabQueue(q, [{ biomass: 1 }], FAB_SECONDS * 5);
    expect(stuck.state.queue).toHaveLength(2);
    expect(stuck.state.output).toEqual({});
  });
});

describe('hauler drones', () => {
  const chest = (inventory: ChestState['inventory']): ChestState => ({ kind: 'chest', inventory });
  it('empty drills into the nearest crate with room, then feed machines from crates', () => {
    const holders: Holder[] = [
      { x: 0, z: 0, state: { kind: 'drill', node: 'ferrite', hopper: { ferrite: 5 }, t: 0 } },
      { x: 30, z: 0, state: chest({}) },
      { x: 5, z: 0, state: chest({}) },
      { x: 10, z: 0, state: newProcessor('smelter') },
    ];
    const first = planHaul(holders, { x: 0, z: 0 });
    expect(first).toEqual({ from: 0, to: 2, item: 'ferrite', qty: 5 });
    const moved = applyHaul(holders[0].state, holders[2].state, first!);
    holders[0] = { ...holders[0], state: moved.from };
    holders[2] = { ...holders[2], state: moved.to };
    const second = planHaul(holders, { x: 0, z: 0 });
    expect(second).toEqual({ from: 2, to: 3, item: 'ferrite', qty: 5 });
    const fed = applyHaul(holders[2].state, holders[3].state, second!);
    expect(fed.to).toMatchObject({ queue: ['ferrite', 'ferrite', 'ferrite', 'ferrite', 'ferrite'] });
    expect(fed.from).toEqual(chest({}));
  });

  it('ignore anything out of range', () => {
    const holders: Holder[] = [{ x: 0, z: 0, state: { kind: 'drill', node: 'rock', hopper: { regolith: 3 }, t: 0 } }, { x: 200, z: 0, state: chest({}) }];
    expect(planHaul(holders, { x: 0, z: 0 })).toBeNull();
  });
});

describe('saves', () => {
  it('fabricators from before queues load with an empty queue', () => {
    const s = parseSave(JSON.stringify({ ...good, pieces: [{ kind: 'fabricator', x: 0, z: 0, rot: 0, hp: 100, y: 0 }] }));
    expect(s.pieces[0].state).toEqual({ kind: 'fabqueue', queue: [], t: 0, output: {} });
    expect(() => parseSave(JSON.stringify({ ...good, pieces: [{ kind: 'fabricator', x: 0, z: 0, rot: 0, hp: 100, y: 0, state: { kind: 'fabqueue', queue: ['shard_club'], t: 0, output: {} } }] }))).toThrow(/queueable/);
  });
});
