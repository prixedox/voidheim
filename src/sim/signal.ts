// The Signal: logs left by the Holders, the expedition that reached this moon before you. Each Signal Relay
// holds one log, and each kind of dungeon holds one in its reward room. Logs tell the story behind the
// ending's choice; none of them is needed to reach it. Pure.
import { BOSS_IDS, type BossId } from './bosses';
import type { DungeonKind } from './dungeon';
import type { Poi } from './poi';

export interface HolderLog {
  title: string;
  /** Who recorded it. */
  by: string;
  text: string;
}

/** Two logs per Apex, in the order of the relays that reveal it; they run outward from the crash site. */
export const RELAY_LOGS: Record<BossId, [HolderLog, HolderLog]> = {
  brood_mother: [
    {
      title: 'Landfall', by: 'Commander Ilse Varga',
      text: 'Holder log, day 1. The Long Hold came down in one piece, which is more than the survey promised. The air is poison and the ground is soft, and under everything the scanner picks up a hum. We are raising the first relay to find out what is humming.',
    },
    {
      title: 'The hum', by: 'Commander Ilse Varga',
      text: 'Day 40. The relay hears it clearly now: a slow pulse running through the soil, faster near the nests. Ota thinks it is the moon\'s version of a nervous system. I think we have landed on something that is awake.',
    },
  ],
  elder: [
    {
      title: 'Mycelium', by: 'Dr. Ren Ota',
      text: 'The fungal forest carries the pulse a hundred times faster than bare rock. I cut one stalk and the whole grove went dark on the scanner for an hour. We have stopped cutting stalks near the relays.',
    },
    {
      title: 'The Elder', by: 'Dr. Ren Ota',
      text: 'Something old sits where the spore lines meet. It does not attack the relays. It settles beside them, the way we do when we are listening.',
    },
  ],
  leviathan: [
    {
      title: 'Acid', by: 'Commander Ilse Varga',
      text: 'We lost two crew in the marsh this week. The acid is not weather. It pools where the pulse is weakest, like a wound that will not close. We are building vaults to keep the relays dry.',
    },
    {
      title: 'Answer', by: 'Dr. Ren Ota',
      text: 'Day 212. We sent a pattern down the relay net, a count from one to seven. The moon sent it back. Then it sent eight.',
    },
  ],
  wyrm: [
    {
      title: 'Two halves', by: 'Commander Ilse Varga',
      text: 'Half the crew wants to repair the drive and leave before the moon learns any more about us. The other half wants to stay and keep talking. I keep the peace by keeping everyone busy.',
    },
    {
      title: 'Cold storage', by: 'Quartermaster Abe Linde',
      text: 'We are burying a habitat in the ice: seed stock, drive parts, every log. If we leave, whoever comes next will find it. If we stay, it is our insurance.',
    },
  ],
  queen: [
    {
      title: 'Crystal memory', by: 'Dr. Ren Ota',
      text: 'The void crystals hold the pulse the way a battery holds charge. The moon has been remembering us in them: every word we sent, every death in the marsh. All of it, kept in crystal.',
    },
    {
      title: 'The last relay', by: 'Commander Ilse Varga',
      text: 'The last relay is up. The whole net answers now, from the plains to the shard fields. Tomorrow we vote.',
    },
  ],
};

/** One log in each kind of dungeon's reward room. */
export const SITE_LOGS: Record<DungeonKind, HolderLog> = {
  crypt: {
    title: 'The lander', by: 'Dr. Ren Ota',
    text: 'The spores took the lander in one season. They did not eat it. They wrapped it, carefully, the way you wrap something you mean to keep.',
  },
  drowned: {
    title: 'Every vault floods', by: 'Relay maintenance',
    text: 'Every vault floods sooner or later. We drain them and the moon fills them again. Ota says it is not hostile. It just does not understand walls.',
  },
  icecave: {
    title: 'The vote', by: 'Commander Ilse Varga',
    text: 'Thirty-one to leave, twenty-nine to stay. The drive takes thirty-one. Those who stay keep the relays running, so the moon has someone to talk to. Those who leave remember us.',
  },
  hive: {
    title: 'Why you fell', by: 'Unsigned',
    text: 'The ship left at dawn and the moon went quiet for nine days. Then it called again, on our frequency, out past the gas giant. If you are hearing this, that is why you fell. It was calling for them. It found you.',
  },
};

export type LogId = `relay:${BossId}:${0 | 1}` | `site:${DungeonKind}`;

export const LOG_IDS: LogId[] = [
  ...BOSS_IDS.flatMap((b) => [`relay:${b}:0`, `relay:${b}:1`] as LogId[]),
  ...(Object.keys(SITE_LOGS) as DungeonKind[]).map((k): LogId => `site:${k}`),
];

export function holderLog(id: LogId): HolderLog {
  const [kind, a, b] = id.split(':');
  if (kind === 'relay') return RELAY_LOGS[a as BossId][Number(b) as 0 | 1];
  return SITE_LOGS[a as DungeonKind];
}

/** The log a relay holds: relays revealing the same Apex take its logs in order of their ids. */
export function relayLog(pois: Poi[], relay: Poi): LogId {
  if (relay.kind !== 'spire' || !relay.reveals) throw new Error(`POI ${relay.id} is not a Signal Relay`);
  const boss = relay.reveals;
  const index = pois.filter((p) => p.kind === 'spire' && p.reveals === boss).sort((a, b) => a.id - b.id).indexOf(relay);
  if (index !== 0 && index !== 1) throw new Error(`Relay ${relay.id} is number ${index} for the ${boss}; each Apex has two`);
  return `relay:${boss}:${index}`;
}

/** Record a log; null if it was already found. */
export function findLog(logs: LogId[], id: LogId): LogId[] | null {
  return logs.includes(id) ? null : [...logs, id];
}
