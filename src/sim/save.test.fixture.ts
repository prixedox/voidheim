// A complete, valid current-version save used by several tests.
import { SAVE_VERSION, type SaveData } from './save';
import { encodeExplored, newExplored } from './explore';
import { newSkills } from './skills';
import { START_TECH } from './research';

const good: SaveData = {
  version: SAVE_VERSION,
  seed: 7,
  player: { x: 1, y: 3.2, z: 2 },
  progress: {
    inventory: { regolith: 3 },
    gear: [{ uid: 1, id: 'multitool', quality: 1, durability: 50 }, { uid: 2, id: 'hide_vest', quality: 1, durability: 200 }],
    equipped: { hand: 1, chest: 2 },
    o2Tanks: 1,
    nextUid: 3,
    modules: ['jetpack'],
    research: { data: 12, unlocked: [...START_TECH, 'bolt_caster'], seen: { 'creature:skitter': 2, 'node:rock': 1 }, studied: ['drifter'], insights: ['flare'], logs: ['relay:brood_mother:0', 'site:hive'] },
  },
  skills: { ...newSkills(), blades: 12.5 },
  pieces: [
    { kind: 'wall', x: 1, z: 2, rot: 1, hp: 150, y: 2.8 },
    { kind: 'door', x: 3, z: 2, rot: 1, hp: 150, y: 0, open: true },
    { kind: 'smelter', x: 5, z: 5, rot: 0, hp: 200, y: 0, state: { kind: 'smelter', queue: ['ferrite'], fuel: 0, timer: 2, output: { ferrite_bar: 1 } } },
    { kind: 'battery', x: 5, z: 7, rot: 0, hp: 120, y: 0, state: { kind: 'battery', charge: 600 } },
    { kind: 'biomass_burner', x: 7, z: 7, rot: 0, hp: 150, y: 0, state: { kind: 'burner', fuel: 4, burn: 12 } },
    { kind: 'airlock', x: 3, z: 4, rot: 1, hp: 200, y: 0, open: true },
    { kind: 'sled', x: 9, z: 9, rot: 0, hp: 300, y: 0, state: { kind: 'sled', heading: 1.5, cargo: { ferrite: 30, regolith: 12 } } },
    { kind: 'landing_beacon', x: 11, z: 9, rot: 0, hp: 100, y: 0, state: { kind: 'beacon', tag: 'ridge' } },
    { kind: 'chest', x: 7, z: 5, rot: 0, hp: 100, y: 0, state: { kind: 'chest', inventory: { biomass: 9 } } },
    { kind: 'portal', x: 9, z: 5, rot: 0, hp: 200, y: 0, state: { kind: 'portal', tag: 'home' } },
  ],
  time: 100,
  bossesDefeated: ['brood_mother'],
  caches: [{ id: 1, x: 5, z: 6, inventory: { ferrite: 2 }, gear: [{ uid: 9, id: 'shard_club', quality: 1, durability: 10 }], equipped: { hand: 9 } }],
  foods: [{ item: 'ration', remaining: 120 }],
  explored: encodeExplored(newExplored()),
  stats: { deaths: 1, kills: 4, crafted: 2 },
  world: { revealed: ['elder'], looted: [3], nests: [5, 6], vaults: [], depleted: [[12, 900]], dungeonChests: ['40:3'], cleared: [40], meteorites: [{ id: 1, x: 50, z: 60, hp: 40 }], shuttleRepaired: true },
  tamed: [{ kind: 'drifter', x: 3, z: 4, saddled: false, stars: 1, fed: 100 }, { kind: 'tusker', x: 5, z: 4, saddled: true, stars: 0, fed: 0 }],
  pins: [{ x: 10, z: 20, label: 'iron' }],
  hints: ['start'],
  statuses: { morale: 300 },
  spawn: { x: 4, z: 5 },
  terrain: { d: [1000, -20, 1001, 7], p: [1000] },
  pilot: 'Vega',
  bench: [],
};

export default good;
