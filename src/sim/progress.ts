// The player's belongings: stackable inventory, gear instances, what is equipped, the suit's life support
// tanks and modules, and research. Pure.
import { inventoryWeight, type Inventory } from './items';
import {
  GEAR, isBroken, maxDurability, newGear, scaledArmor, SLOTS, type GearEffect, type GearId, type GearInstance, type Slot,
} from './gear';
import { newResearch, type Research } from './research';

/** Suit modules, fitted at a fabricator once researched. */
export const SUIT_MODULES = {
  jetpack: { name: 'Jetpack', description: 'Hold Space in the air to thrust upward. Uses suit energy.' },
  grapple: { name: 'Grapple', description: 'R pulls you to the ground or structure you aim at, up to 20 m — or into a creature for a heavy grapple strike. Uses suit energy.' },
  deep_scanner: { name: 'Deep Scanner', description: 'The visor (C) scans twice as far and tracks Apex lifeforms through terrain.' },
  servo: { name: 'Servo Joints', description: 'Sprint 10 % faster, jump 15 % higher, sprinting tires you less.' },
} as const;
export type SuitModule = keyof typeof SUIT_MODULES;
export const SUIT_MODULE_IDS = Object.keys(SUIT_MODULES) as SuitModule[];

export const MAX_O2_TANKS = 3;
export const O2_PER_TANK = 50;
export const BASE_CARRY = 300;

export interface Progress {
  inventory: Inventory;
  gear: GearInstance[];
  /** Slot → uid of the equipped gear instance. */
  equipped: Partial<Record<Slot, number>>;
  /** Life support tiers fitted (each +50 max oxygen). */
  o2Tanks: number;
  nextUid: number;
  modules: SuitModule[];
  research: Research;
}

export function newProgress(): Progress {
  return { inventory: {}, gear: [newGear(1, 'multitool')], equipped: { hand: 1 }, o2Tanks: 0, nextUid: 2, modules: [], research: newResearch() };
}

export function hasModule(p: Progress, m: SuitModule): boolean {
  return p.modules.includes(m);
}

export function addGear(p: Progress, id: GearId, quality = 1): Progress {
  return { ...p, gear: [...p.gear, newGear(p.nextUid, id, quality)], nextUid: p.nextUid + 1 };
}

export function findGear(p: Progress, uid: number): GearInstance {
  const g = p.gear.find((x) => x.uid === uid);
  if (!g) throw new Error(`No gear with uid ${uid}`);
  return g;
}

export function equippedIn(p: Progress, slot: Slot): GearInstance | null {
  const uid = p.equipped[slot];
  return uid === undefined ? null : (p.gear.find((g) => g.uid === uid) ?? null);
}

export function isEquipped(p: Progress, uid: number): boolean {
  return Object.values(p.equipped).includes(uid);
}

/** Equip, or unequip if already worn. A two-handed weapon and a shield exclude each other. */
export function toggleEquip(p: Progress, uid: number): Progress {
  const g = findGear(p, uid);
  const def = GEAR[g.id];
  const equipped = { ...p.equipped };
  if (equipped[def.slot] === uid) {
    delete equipped[def.slot];
    return { ...p, equipped };
  }
  equipped[def.slot] = uid;
  if (def.slot === 'hand' && def.twoHanded) delete equipped.offhand;
  if (def.slot === 'offhand') {
    const handItem = equippedIn(p, 'hand');
    if (handItem && GEAR[handItem.id].twoHanded) delete equipped.hand;
  }
  return { ...p, equipped };
}

export function removeGear(p: Progress, uid: number): Progress {
  const equipped = Object.fromEntries(Object.entries(p.equipped).filter(([, u]) => u !== uid)) as Progress['equipped'];
  return { ...p, gear: p.gear.filter((g) => g.uid !== uid), equipped };
}

export function replaceGear(p: Progress, next: GearInstance): Progress {
  return { ...p, gear: p.gear.map((g) => (g.uid === next.uid ? next : g)) };
}

/** Wear down a gear instance; never below zero. */
export function wear(p: Progress, uid: number, amount: number): Progress {
  const g = findGear(p, uid);
  return replaceGear(p, { ...g, durability: Math.max(0, g.durability - amount) });
}

export function repairGear(p: Progress, uid: number): Progress {
  const g = findGear(p, uid);
  return replaceGear(p, { ...g, durability: maxDurability(GEAR[g.id], g.quality) });
}

export function carryWeight(p: Progress): number {
  return inventoryWeight(p.inventory) + p.gear.reduce((w, g) => w + GEAR[g.id].weight, 0);
}

/** A teleport jump draws this much stored energy (kJ) per 25 kg carried. Anything can go through. */
export const TELEPORT_KJ_PER_LOAD = 60;
export const TELEPORT_LOAD_KG = 25;

export function teleportEnergy(p: Progress): number {
  return TELEPORT_KJ_PER_LOAD * Math.max(1, Math.ceil(carryWeight(p) / TELEPORT_LOAD_KG));
}

export const CARGO_BELT_CARRY = 150;

/** Carry limit: the base, a Cargo Belt, and any temporary bonus (a Burden Tonic). */
export function maxCarry(p: Progress, bonus = 0): number {
  return BASE_CARRY + (hasEffect(p, 'carry') ? CARGO_BELT_CARRY : 0) + bonus;
}

export function isEncumbered(p: Progress, bonus = 0): boolean {
  return carryWeight(p) > maxCarry(p, bonus);
}

/** Working (unbroken) equipped gear. */
export function activeGear(p: Progress): GearInstance[] {
  return SLOTS.map((s) => equippedIn(p, s)).filter((g): g is GearInstance => g !== null && !isBroken(g));
}

// ---------- armour sets ----------

export type ArmorSet = 'hide' | 'duralloy' | 'ironite' | 'frost' | 'crystal';

/** Wearing all three pieces of one set: armour multiplier, stamina regen multiplier, and an effect. */
export const SET_BONUS: Record<ArmorSet, { armor: number; staminaRegen: number; effect?: GearEffect; text: string }> = {
  hide: { armor: 1, staminaRegen: 1.15, text: 'Hide set: stamina regen +15 %.' },
  duralloy: { armor: 1.1, staminaRegen: 1, text: 'Duralloy set: armour +10 %.' },
  ironite: { armor: 1.15, staminaRegen: 1, text: 'Ironite set: armour +15 %.' },
  frost: { armor: 1, staminaRegen: 1, effect: 'thermal', text: 'Frostguard set: no Freezing.' },
  crystal: { armor: 1.1, staminaRegen: 1.15, text: 'Crystal set: armour +10 %, stamina regen +15 %.' },
};

/** The set whose head, chest and leg pieces are all worn and unbroken, if any. */
export function armorSet(p: Progress): ArmorSet | null {
  const tiers = (['head', 'chest', 'legs'] as const).map((s) => {
    const g = equippedIn(p, s);
    return g && !isBroken(g) ? g.id.split('_')[0] : null;
  });
  const t = tiers[0];
  return t && tiers.every((x) => x === t) && t in SET_BONUS ? (t as ArmorSet) : null;
}

export function totalArmor(p: Progress): number {
  const set = armorSet(p);
  const base = activeGear(p).reduce((a, g) => a + scaledArmor(GEAR[g.id], g.quality), 0);
  return set ? base * SET_BONUS[set].armor : base;
}

export function hasEffect(p: Progress, effect: GearEffect): boolean {
  const set = armorSet(p);
  return activeGear(p).some((g) => GEAR[g.id].effect === effect) || (set !== null && SET_BONUS[set].effect === effect);
}

/** Stamina regen multiplier from gear: a Shard Cape and an armour set. */
export function gearStaminaRegen(p: Progress): number {
  const set = armorSet(p);
  return (hasEffect(p, 'vigor') ? 1.3 : 1) * (set ? SET_BONUS[set].staminaRegen : 1);
}

export function speedModifier(p: Progress): number {
  return activeGear(p).reduce((s, g) => s + (GEAR[g.id].speed ?? 0), 0);
}
