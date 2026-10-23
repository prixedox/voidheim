// Equippable gear: weapons, tools, shields, armor, utility. Instances carry quality and durability. Pure.
import type { Item } from './items';
import type { SkillId } from './skills';

export type DamageType = 'slash' | 'blunt' | 'pierce' | 'plasma' | 'frost' | 'toxin';
export const DAMAGE_TYPES: DamageType[] = ['slash', 'blunt', 'pierce', 'plasma', 'frost', 'toxin'];
export type Damage = Partial<Record<DamageType, number>>;

export type Slot = 'hand' | 'offhand' | 'head' | 'chest' | 'legs' | 'back' | 'utility';
export const SLOTS: Slot[] = ['hand', 'offhand', 'head', 'chest', 'legs', 'back', 'utility'];

export type HarvestKind = 'chop' | 'mine';
/** Utility effects: Thermal (no Freezing), Filter (no Poisoned from air/acid), Resonator (shows argentite), Carry (+150 kg). */
export type GearEffect = 'thermal' | 'filter' | 'resonator' | 'carry' | 'vigor';

export interface GearDef {
  name: string;
  slot: Slot;
  weight: number;
  durability: number;
  maxQuality: number;
  description: string;
  // Hand items
  damage?: Damage;
  skill?: SkillId;
  stamina?: number;
  range?: number;
  twoHanded?: true;
  /** Heavy attack (MMB): damage multiplier, stamina, and radius if it hits everything around you. */
  heavy?: { mult: number; stamina: number; aoe?: number };
  harvest?: Partial<Record<HarvestKind, { tier: number; power: number }>>;
  /** Ranged weapons fire the first ammo in this list that you carry. */
  ammo?: Item[];
  // Blocking: shields have high block power, weapons a little.
  block?: number;
  parry?: number;
  // Armor
  armor?: number;
  effect?: GearEffect;
  /** Movement speed modifier while worn (heavy armor is negative). */
  speed?: number;
  /** Seconds between swings, as a multiple of the default (knives are quick, crossbows slow). */
  attackSpeed?: number;
  /** Damage multiplier on an unaware creature (default 3). */
  backstab?: number;
  /** Heavy attack throws it; it lands where it hits, to be picked up again. */
  throwable?: true;
}

const hand = (d: Omit<GearDef, 'slot' | 'maxQuality'> & { maxQuality?: number }): GearDef => ({ slot: 'hand', maxQuality: 4, ...d });
const armor = (slot: Slot, name: string, armorValue: number, weight: number, durability: number, extra: Partial<GearDef> = {}): GearDef => ({
  name, slot, weight, durability, maxQuality: 4, armor: armorValue, description: `${armorValue} armor.`, ...extra,
});

const GEAR_TABLE = {
  // Tier 0 — plains
  multitool: hand({ name: 'Multitool', weight: 2, durability: 120, maxQuality: 1, description: 'Chops stalks, chips rock. Weak in a fight.',
    damage: { slash: 6 }, skill: 'blades', stamina: 6, range: 2.4, block: 4, parry: 1.5,
    harvest: { chop: { tier: 0, power: 12 }, mine: { tier: 0, power: 12 } } }),
  terraformer: hand({ name: 'Terraformer', weight: 3, durability: 200, maxQuality: 1,
    description: 'Shapes the ground: dig, raise, level, pave (T switches). Digging yields regolith; raising and paving cost it.',
    damage: { blunt: 4 }, skill: 'mining', stamina: 5, range: 2.4 }),
  shard_club: hand({ name: 'Shard Club', weight: 2.5, durability: 100, description: 'Blunt. Staggers well.',
    damage: { blunt: 14 }, skill: 'clubs', stamina: 7, range: 2.5, block: 6, parry: 2, heavy: { mult: 2.5, stamina: 20 } }),
  flint_spear: hand({ name: 'Flint Spear', weight: 2, durability: 100, description: 'Pierce. Long reach.',
    damage: { pierce: 15 }, skill: 'spears', stamina: 7, range: 3.2, block: 4, parry: 1.5, heavy: { mult: 2, stamina: 18 }, throwable: true }),
  chitin_knife: hand({ name: 'Chitin Knife', weight: 0.5, durability: 100, description: 'Quick slash. Six times the damage on a creature that hasn\'t noticed you.',
    damage: { slash: 9 }, skill: 'knives', stamina: 4, range: 2, block: 3, parry: 2, attackSpeed: 0.6, backstab: 6, heavy: { mult: 2, stamina: 12 } }),
  hide_cape: { name: 'Hide Mantle', slot: 'back', weight: 1, durability: 200, maxQuality: 1, description: 'Light and warm enough: +5 % speed.', speed: 0.05 },
  bolt_caster: hand({ name: 'Bolt Caster', weight: 2, durability: 100, twoHanded: true, description: 'Fires bolts. Two-handed.',
    damage: { pierce: 18 }, skill: 'ranged', stamina: 5, range: 60, ammo: ['ironite_bolt', 'flint_bolt'] }),
  hide_hood: armor('head', 'Hide Hood', 2, 1, 200),
  hide_vest: armor('chest', 'Hide Vest', 3, 3, 200),
  hide_leggings: armor('legs', 'Hide Leggings', 2, 2, 200),
  // Tier 1 — boss 1 / spore forest
  mandible_pick: hand({ name: 'Mandible Pick', weight: 3, durability: 160, description: 'Mines ferrite and stannite.',
    damage: { pierce: 10 }, skill: 'mining', stamina: 8, range: 2.5, harvest: { mine: { tier: 1, power: 20 } } }),
  duralloy_axe: hand({ name: 'Duralloy Axe', weight: 2.5, durability: 175, description: 'Fells sporewood trees.',
    damage: { slash: 20 }, skill: 'chopping', stamina: 8, range: 2.5, block: 6, parry: 1.5, harvest: { chop: { tier: 1, power: 30 } } }),
  duralloy_pick: hand({ name: 'Duralloy Pick', weight: 3, durability: 200, description: 'Mines salvage.',
    damage: { pierce: 14 }, skill: 'mining', stamina: 8, range: 2.5, harvest: { mine: { tier: 2, power: 30 } } }),
  duralloy_blade: hand({ name: 'Duralloy Blade', weight: 1.5, durability: 200, description: 'Slash. Fast combo.',
    damage: { slash: 30 }, skill: 'blades', stamina: 7, range: 2.5, block: 10, parry: 2, heavy: { mult: 2.5, stamina: 18 } }),
  duralloy_mace: hand({ name: 'Duralloy Mace', weight: 2.5, durability: 200, description: 'Blunt. Crushes husks and blobs.',
    damage: { blunt: 30 }, skill: 'clubs', stamina: 8, range: 2.5, block: 10, parry: 2, heavy: { mult: 2.5, stamina: 22 } }),
  mycelial_maul: hand({ name: 'Mycelial Maul', weight: 5, durability: 240, twoHanded: true,
    description: 'Grown around a Warden Heart. Two-handed blunt; heavy attack bursts all around you.',
    damage: { blunt: 40, toxin: 8 }, skill: 'clubs', stamina: 12, range: 2.8, block: 14, parry: 1.5, heavy: { mult: 1.8, stamina: 28, aoe: 4 } }),
  duralloy_knife: hand({ name: 'Duralloy Knife', weight: 0.6, durability: 160, description: 'Quick slash; deadly from behind.',
    damage: { slash: 22 }, skill: 'knives', stamina: 4, range: 2, block: 4, parry: 2, attackSpeed: 0.6, backstab: 6, heavy: { mult: 2, stamina: 12 } }),
  duralloy_battleaxe: hand({ name: 'Duralloy Splitter', weight: 4, durability: 220, twoHanded: true, description: 'Two-handed slash; heavy attack cleaves all around. Fells trees too.',
    damage: { slash: 40 }, skill: 'axes', stamina: 12, range: 2.8, block: 12, parry: 1.5, heavy: { mult: 1.5, stamina: 26, aoe: 3.5 },
    harvest: { chop: { tier: 1, power: 35 } } }),
  shock_knuckles: hand({ name: 'Shock Knuckles', weight: 1, durability: 180, description: 'Fists with a charge in them: blunt + plasma, very fast.',
    damage: { blunt: 16, plasma: 6 }, skill: 'fists', stamina: 4, range: 1.8, block: 6, parry: 2, attackSpeed: 0.55, heavy: { mult: 2.2, stamina: 14 } }),
  spore_cape: { name: 'Spore Mantle', slot: 'back', weight: 1, durability: 250, maxQuality: 1, description: 'Woven mycelium filters the air: no Poisoned from fumes.', effect: 'filter' },
  duralloy_buckler: { name: 'Duralloy Buckler', slot: 'offhand', weight: 3, durability: 200, maxQuality: 4,
    description: 'Small shield. Great parry.', block: 25, parry: 2.5 },
  duralloy_helm: armor('head', 'Duralloy Helm', 6, 3, 300),
  duralloy_plate: armor('chest', 'Duralloy Plate', 7, 8, 300, { speed: -0.03 }),
  duralloy_greaves: armor('legs', 'Duralloy Greaves', 6, 6, 300, { speed: -0.02 }),
  // Tier 2 — marsh
  ironite_pick: hand({ name: 'Ironite Pick', weight: 3, durability: 250, description: 'Mines argentite.',
    damage: { pierce: 20 }, skill: 'mining', stamina: 8, range: 2.5, harvest: { mine: { tier: 3, power: 40 } } }),
  ironite_sword: hand({ name: 'Ironite Sword', weight: 1.5, durability: 250, description: 'Slash.',
    damage: { slash: 45 }, skill: 'blades', stamina: 8, range: 2.6, block: 14, parry: 2, heavy: { mult: 2.5, stamina: 20 } }),
  ironite_maul: hand({ name: 'Ironite Maul', weight: 5, durability: 250, twoHanded: true, description: 'Two-handed blunt. Heavy attack slams all around you.',
    damage: { blunt: 60 }, skill: 'clubs', stamina: 14, range: 2.8, block: 20, parry: 1.5, heavy: { mult: 1.6, stamina: 30, aoe: 4 } }),
  ironite_lance: hand({ name: 'Ironite Lance', weight: 3, durability: 250, description: 'Pierce. Long reach.',
    damage: { pierce: 50 }, skill: 'spears', stamina: 9, range: 3.4, block: 10, parry: 1.5, heavy: { mult: 2, stamina: 20 }, throwable: true }),
  ironite_atgeir: hand({ name: 'Ironite Arc Lance', weight: 4, durability: 260, twoHanded: true, description: 'Two-handed polearm; heavy attack sweeps a full circle.',
    damage: { pierce: 48 }, skill: 'polearms', stamina: 10, range: 3.4, block: 14, parry: 1.5, heavy: { mult: 1.3, stamina: 24, aoe: 4.5 } }),
  ironite_crossbow: hand({ name: 'Ironite Crossbow', weight: 3, durability: 250, twoHanded: true, description: 'Slow, heavy-hitting bolts. Two-handed.',
    damage: { pierce: 45 }, skill: 'ranged', stamina: 3, range: 60, attackSpeed: 1.8, ammo: ['ironite_bolt', 'flint_bolt'] }),
  sentinel_harpoon: hand({ name: 'Sentinel Harpoon', weight: 3, durability: 280, description: 'Pierce + toxin, driven by a Sentinel Core. Longest reach.',
    damage: { pierce: 55, toxin: 15 }, skill: 'spears', stamina: 9, range: 3.8, block: 10, parry: 1.5, heavy: { mult: 2.2, stamina: 22 }, throwable: true }),
  tower_shield: { name: 'Ironite Tower Shield', slot: 'offhand', weight: 8, durability: 300, maxQuality: 4,
    description: 'Huge block, poor parry.', block: 45, parry: 1, speed: -0.05 },
  ironite_helm: armor('head', 'Ironite Helm', 10, 4, 400),
  ironite_plate: armor('chest', 'Ironite Plate', 11, 10, 400, { speed: -0.03 }),
  ironite_greaves: armor('legs', 'Ironite Greaves', 10, 8, 400, { speed: -0.02 }),
  filter_mask: { name: 'Filter Mask', slot: 'utility', weight: 1, durability: 300, maxQuality: 1,
    description: 'Breathe through acid fumes: no Poisoned from the marsh.', effect: 'filter' },
  cargo_belt: { name: 'Cargo Belt', slot: 'utility', weight: 1, durability: 500, maxQuality: 1,
    description: 'A grav coil on a harness: +150 carry weight.', effect: 'carry' },
  resonator: { name: 'Resonator', slot: 'utility', weight: 1, durability: 400, maxQuality: 1,
    description: 'Pings buried argentite veins nearby.', effect: 'resonator' },
  // Tier 3 — frost
  argentite_blade: hand({ name: 'Argentite Blade', weight: 1.5, durability: 300, description: 'Slash + frost.',
    damage: { slash: 55, frost: 25 }, skill: 'blades', stamina: 8, range: 2.6, block: 18, parry: 2, heavy: { mult: 2.5, stamina: 20 } }),
  fang_blade: hand({ name: 'Fang Blade', weight: 1.2, durability: 320, description: 'The Matriarch\'s fang on an argentite hilt. Fast slash + frost.',
    damage: { slash: 60, frost: 35 }, skill: 'blades', stamina: 7, range: 2.6, block: 18, parry: 2.5, heavy: { mult: 2.5, stamina: 18 } }),
  argentite_knife: hand({ name: 'Argentite Knife', weight: 0.6, durability: 260, description: 'Slash + frost; deadly from behind.',
    damage: { slash: 38, frost: 12 }, skill: 'knives', stamina: 4, range: 2, block: 6, parry: 2.5, attackSpeed: 0.6, backstab: 6, heavy: { mult: 2, stamina: 12 } }),
  pelt_cape: { name: 'Pelt Mantle', slot: 'back', weight: 1.5, durability: 300, maxQuality: 1, description: 'Frost pelt: no Freezing.', effect: 'thermal' },
  argentite_pick: hand({ name: 'Argentite Pick', weight: 3, durability: 300, description: 'Mines void crystal.',
    damage: { pierce: 26 }, skill: 'mining', stamina: 8, range: 2.5, harvest: { mine: { tier: 4, power: 50 } } }),
  thermal_cloak: { name: 'Thermal Cloak', slot: 'utility', weight: 1, durability: 400, maxQuality: 1,
    description: 'Woven frost pelt with heating wire: no Freezing.', effect: 'thermal' },
  frost_helm: armor('head', 'Frostguard Helm', 14, 3, 450),
  frost_plate: armor('chest', 'Frostguard Plate', 15, 8, 450),
  frost_greaves: armor('legs', 'Frostguard Greaves', 14, 6, 450),
  // Tier 4 — forge
  crystal_lance: hand({ name: 'Crystal Lance', weight: 3, durability: 350, description: 'Pierce + plasma. Made for queens.',
    damage: { pierce: 70, plasma: 20 }, skill: 'spears', stamina: 9, range: 3.6, block: 14, parry: 1.5, heavy: { mult: 2, stamina: 22 }, throwable: true }),
  shard_cape: { name: 'Shard Mantle', slot: 'back', weight: 1, durability: 350, maxQuality: 1, description: 'Shardback plates hum with charge: stamina regen +30 %.', effect: 'vigor' },
  void_blade: hand({ name: 'Void Blade', weight: 1.5, durability: 350, description: 'Slash + plasma.',
    damage: { slash: 75, plasma: 25 }, skill: 'blades', stamina: 8, range: 2.7, block: 22, parry: 2, heavy: { mult: 2.5, stamina: 20 } }),
  tyrant_aegis: { name: 'Tyrant Aegis', slot: 'offhand', weight: 6, durability: 400, maxQuality: 4,
    description: 'A Hive Tyrant\'s carapace. Huge block that still parries.', block: 60, parry: 2, speed: -0.03 },
  crystal_helm: armor('head', 'Crystal Helm', 18, 3, 500),
  crystal_plate: armor('chest', 'Crystal Plate', 20, 8, 500),
  crystal_greaves: armor('legs', 'Crystal Greaves', 18, 6, 500),
} as const satisfies Record<string, GearDef>;

export type GearId = keyof typeof GEAR_TABLE;
export const GEAR: Record<GearId, GearDef> = GEAR_TABLE;
export const GEAR_IDS = Object.keys(GEAR_TABLE) as GearId[];

export function isGear(id: string): id is GearId {
  return id in GEAR;
}

export function gearDef(id: GearId): GearDef {
  return GEAR[id];
}

export interface GearInstance {
  uid: number;
  id: GearId;
  quality: number;
  durability: number;
}

const q1 = (q: number) => q - 1;

export function scaledDamage(def: GearDef, quality: number): Damage {
  const out: Damage = {};
  for (const [type, v] of Object.entries(def.damage ?? {}) as [DamageType, number][]) out[type] = v * (1 + 0.2 * q1(quality));
  return out;
}

export function scaledArmor(def: GearDef, quality: number): number {
  return (def.armor ?? 0) * (1 + 0.25 * q1(quality));
}

export function scaledBlock(def: GearDef, quality: number): number {
  return (def.block ?? 0) * (1 + 0.25 * q1(quality));
}

export function scaledHarvest(def: GearDef, kind: HarvestKind, quality: number): { tier: number; power: number } | null {
  const h = def.harvest?.[kind];
  return h ? { tier: h.tier, power: h.power * (1 + 0.2 * q1(quality)) } : null;
}

export function maxDurability(def: GearDef, quality: number): number {
  return Math.round(def.durability * (1 + 0.5 * q1(quality)));
}

export function newGear(uid: number, id: GearId, quality = 1): GearInstance {
  return { uid, id, quality, durability: maxDurability(GEAR[id], quality) };
}

export function isBroken(g: GearInstance): boolean {
  return g.durability <= 0;
}

export function totalDamage(d: Damage): number {
  return Object.values(d).reduce((a, b) => a + (b ?? 0), 0);
}
