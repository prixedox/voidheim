// Dev-only scenarios: prepared saves that start you next to one system, so it can be checked by hand or by a
// headless browser (`?scenario=<name>` in a dev build). They are built from the save format, so a change to it
// breaks them loudly instead of silently. Never shipped: main.ts imports this only under import.meta.env.DEV.
import { newSave } from '../game/game';
import { JUMP_DRIVE_REPAIR } from '../game/orbit';
import { DAY_LENGTH } from '../game/world';
import { wideSeed } from '../sim/terrain';
import { BOSS_IDS, lairPosition, type BossId } from '../sim/bosses';
import { eventFor } from '../sim/events';
import { newGear } from '../sim/gear';
import { merge, type Inventory } from '../sim/items';
import { generatePois } from '../sim/poi';
import { TECH_IDS } from '../sim/research';
import { PIECES, WALL_HEIGHT } from '../sim/build';
import type { SavedPiece, SaveData } from '../sim/save';
import { LOG_IDS } from '../sim/signal';

/** Every scenario lives on this seed, so positions stay the same between runs. */
const SEED = 42;

function pois() {
  const lairs = Object.fromEntries(BOSS_IDS.map((b) => [b, lairPosition(SEED, b)])) as Record<BossId, { x: number; z: number }>;
  return generatePois(SEED, lairs);
}

/** A fresh world on the scenario seed with everything researched and `inventory` carried. */
function base(inventory: Inventory = {}): SaveData {
  const s = newSave(SEED);
  return { ...s, progress: { ...s.progress, inventory, research: { ...s.progress.research, unlocked: [...TECH_IDS], data: 500 } } };
}

const piece = (kind: SavedPiece['kind'], x: number, z: number, rot = 0, state?: SavedPiece['state'], y: number | null = null): SavedPiece =>
  ({ kind, x, z, rot, hp: PIECES[kind].maxHp, y, ...(state ? { state } : {}) });

/** The pod's flattened ground puts floor plates here; walls stand on them and roofs on the walls. */
const FLOOR_Y = -0.05;
const WALL_Y = FLOOR_Y + 0.2;
const ROOF_Y = WALL_Y + WALL_HEIGHT;

/** A 1×2 sealed hut on the flat ground by the pod (floor cells at x 7, z −7 and −5), with an O2 generator inside. */
function hut(): SavedPiece[] {
  const at = (kind: SavedPiece['kind'], x: number, z: number, rot: number, y: number) => piece(kind, x, z, rot, undefined, y);
  return [
    at('floor', 7, -7, 0, FLOOR_Y), at('floor', 7, -5, 0, FLOOR_Y), // Two panels rising to meet at a ridge over the middle.
    at('roof', 7, -7, 0, ROOF_Y), at('roof', 7, -5, 2, ROOF_Y),
    at('wall', 7, -8, 0, WALL_Y), at('wall', 7, -4, 0, WALL_Y), at('wall', 6, -7, 1, WALL_Y), at('wall', 6, -5, 1, WALL_Y), at('wall', 8, -7, 1, WALL_Y),
    at('airlock', 8, -5, 1, WALL_Y),
    at('generator', 7, -7, 0, WALL_Y),
  ];
}

/** The first day of the seed whose night brings a swarm. */
function swarmDay(): number {
  for (let day = 0; day < 200; day++) if (eventFor(SEED, day) === 'swarm') return day;
  throw new Error(`No swarm in the first 200 days of seed ${SEED}`);
}

export const SCENARIOS = {
  /** Two metres from the first Signal Relay of the Brood Mother. */
  relay: (): SaveData => {
    const spire = pois().find((p) => p.kind === 'spire' && p.reveals === 'brood_mother');
    if (!spire) throw new Error(`Seed ${SEED} has no Brood Mother relay`);
    const s = base();
    return { ...s, player: { x: spire.x + 2, y: null, z: spire.z } };
  },
  /** At the entrance of an Overgrown Wreck, well armed. */
  dungeon: (): SaveData => {
    const crypt = pois().find((p) => p.kind === 'crypt');
    if (!crypt) throw new Error(`Seed ${SEED} has no crypt`);
    const s = base({ medkit: 10 });
    return { ...s, player: { x: crypt.x + 3, y: null, z: crypt.z }, progress: { ...s.progress, gear: [...s.progress.gear, newGear(2, 'void_blade')], nextUid: 3 } };
  },
  /** At a level 4 fabricator with a Duralloy Blade and the materials to refit it twice. */
  refit: (): SaveData => {
    const s = base({ ironite: 40, sporewood: 20, hide: 20, argentite: 20, frost_pelt: 10, stannite_bar: 10 });
    return {
      ...s,
      pieces: [piece('fabricator', 5, 4), piece('tool_rack', 7, 4), piece('power_coupler', 5, 6), piece('precision_lathe', 3, 4)],
      progress: { ...s.progress, gear: [...s.progress.gear, newGear(2, 'duralloy_blade')], nextUid: 3 },
    };
  },
  /** Beside a powered habitat whose Reclaimer has started, at dusk on a swarm night. */
  reclaimer: (): SaveData => {
    const s = base();
    return {
      ...s,
      time: swarmDay() * DAY_LENGTH + 0.8 * DAY_LENGTH,
      player: { x: 4, y: null, z: -2 },
      pieces: [
        ...hut(),
        piece('battery', 10, -6, 0, { kind: 'battery', charge: 1200 }),
        piece('battery', 10, -4, 0, { kind: 'battery', charge: 1200 }),
        piece('biomass_burner', 10, -8, 0, { kind: 'burner', fuel: 20, burn: 0 }),
        piece('smelter', 12, -8, 0, { kind: 'smelter', queue: [], fuel: 0, timer: 0, output: {} }),
        piece('reclaimer', 12, -5, 0, { kind: 'reclaimer', radius: 10 }),
      ],
    };
  },
  /** A settlement of a hundred pieces by the pod, for measuring frame time with a grown base. */
  town: (): SaveData => {
    const s = base();
    const pieces: SavedPiece[] = [];
    // Ten 1×2 huts in two rows; heights come from the ground and the pieces under them.
    for (let i = 0; i < 10; i++) {
      const x = 14 + (i % 5) * 6;
      const z = i < 5 ? -8 : 2;
      // The front row is composite, the back row timber.
      const t = i < 5 ? '' : 'timber_';
      const k = (kind: string) => (t + kind) as SavedPiece['kind'];
      pieces.push(
        piece(k('floor'), x, z), piece(k('floor'), x, z + 2),
        piece(k('wall'), x, z - 1), piece(k('wall'), x, z + 3), piece(k('wall'), x - 1, z, 1), piece(k('wall'), x - 1, z + 2, 1), piece(k('wall'), x + 1, z, 1),
        t ? piece('timber_door', x + 1, z + 2, 1) : piece('airlock', x + 1, z + 2, 1), piece(k('roof'), x, z), piece(k('roof'), x, z + 2, 2),
        // Gables close both roof ends: rising toward the ridge (rot 3 toward +z, rot 1 toward -z).
        piece(k('gable'), x - 1, z, 3), piece(k('gable'), x - 1, z + 2, 1), piece(k('gable'), x + 1, z, 3), piece(k('gable'), x + 1, z + 2, 1),
      );
    }
    return { ...s, time: DAY_LENGTH * 1.5, player: { x: 10, y: null, z: -3 }, pieces };
  },
  /** A fresh wide world (v7) on the scenario seed. */
  wide: (): SaveData => newSave(wideSeed(SEED)),
  /** Every Holder log found, the jump drive researched and its parts carried. */
  ending: (): SaveData => {
    const s = base(merge(JUMP_DRIVE_REPAIR, { fuel_cell: 5 }));
    return { ...s, progress: { ...s.progress, research: { ...s.progress.research, logs: [...LOG_IDS] } }, world: { ...s.world, shuttleRepaired: true } };
  },
} satisfies Record<string, () => SaveData>;

export type ScenarioName = keyof typeof SCENARIOS;

export function scenarioSave(name: string): SaveData {
  if (!(name in SCENARIOS)) throw new Error(`Unknown scenario "${name}"; try one of ${Object.keys(SCENARIOS).join(', ')}`);
  return SCENARIOS[name as ScenarioName]();
}
