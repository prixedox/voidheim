// Raids: named waves that come for a base with an O2 generator, unlocked as bosses fall. Pure.
import type { BossId } from './bosses';
import type { CreatureKind } from './creatures';

export interface Raid {
  name: string;
  /** Shown when it starts. */
  warning: string;
  /** Unlocked once this boss is dead (null: from the start). */
  after: BossId | null;
  roster: CreatureKind[];
}

export const RAIDS: Raid[] = [
  { name: 'Skitter swarm', warning: 'Chittering in the grass — a swarm is coming.', after: null, roster: ['skitter'] },
  { name: 'Night hunt', warning: 'Howls close in. Nightfangs are hunting your base.', after: null, roster: ['nightfang', 'skitter'] },
  { name: 'Spore drift', warning: 'The air thickens with spores. Sporelings drift toward the walls.', after: 'brood_mother', roster: ['sporeling', 'dart_wasp'] },
  { name: 'Stalker pack', warning: 'Shapes between the trees. Stalkers and spore wolves are coming.', after: 'brood_mother', roster: ['stalker', 'spore_wolf'] },
  { name: 'Brute charge', warning: 'The ground shakes. Brutes and a thornfang are charging.', after: 'brood_mother', roster: ['brute', 'brute', 'thornfang'] },
  { name: 'Bog rising', warning: 'Something climbs out of the marsh: husks and blobs.', after: 'elder', roster: ['husk', 'blob'] },
  { name: 'Spitter swamp', warning: 'Acid spatters the walls. Spitters and swamp raptors are here.', after: 'elder', roster: ['bog_spitter', 'swamp_raptor'] },
  { name: 'Frost howl', warning: 'Frost on the walls and howling: ice stalkers and frost wasps.', after: 'leviathan', roster: ['ice_stalker', 'frost_wasp'] },
  { name: 'Golem march', warning: 'Stone grinds on stone. Golems are marching on you.', after: 'leviathan', roster: ['golem', 'glacier_stego'] },
  { name: 'Scavenger siege', warning: 'Scavengers want your base. Shardbacks lead the way.', after: 'wyrm', roster: ['scavenger', 'shardback'] },
  { name: 'Dune pack', warning: 'Raptors from the wastes, shard wasps overhead.', after: 'wyrm', roster: ['dune_raptor', 'shard_wasp'] },
  { name: 'Void rex', warning: 'A void rex is hunting, and its pack follows.', after: 'wyrm', roster: ['void_rex', 'dune_raptor', 'dune_raptor'] },
];

/** Raids you can face with these bosses beaten. */
export function availableRaids(defeated: BossId[]): Raid[] {
  return RAIDS.filter((r) => r.after === null || defeated.includes(r.after));
}

/** A raid, favouring the ones unlocked most recently (the newest tier is twice as likely). */
export function pickRaid(defeated: BossId[], roll: number): Raid {
  const pool = availableRaids(defeated);
  const newest = pool[pool.length - 1].after;
  const weights = pool.map((r) => (r.after === newest ? 2 : 1));
  const total = weights.reduce((a, b) => a + b, 0);
  let acc = 0;
  for (let i = 0; i < pool.length; i++) {
    acc += weights[i] / total;
    if (roll < acc) return pool[i];
  }
  return pool[pool.length - 1];
}
