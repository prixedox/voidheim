// Damage maths: armor, block, parry, resistances, stagger. Pure.
import { DAMAGE_TYPES, totalDamage, type Damage, type DamageType } from './gear';

/** Valheim's armor curve: flat reduction against big hits, quadratic falloff against small ones. */
export function applyArmor(damage: number, armor: number): number {
  if (damage <= 0) return 0;
  if (armor <= 0) return damage;
  return armor < damage / 2 ? damage - armor : (damage * damage) / (armor * 4);
}

/** Per-type damage multiplier: 0 immune, 0.5 resistant, 1.5 weak, 2 very weak. Missing means 1. */
export type Resistances = Partial<Record<DamageType, number>>;

export function resistedDamage(d: Damage, resist: Resistances): number {
  let total = 0;
  for (const t of DAMAGE_TYPES) total += (d[t] ?? 0) * (resist[t] ?? 1);
  return total;
}

/** Blunt staggers best, pierce worst. */
const STAGGER_WEIGHT: Record<DamageType, number> = { slash: 1, blunt: 1.6, pierce: 0.7, plasma: 0.5, frost: 0.5, toxin: 0 };

export function staggerAmount(d: Damage): number {
  return DAMAGE_TYPES.reduce((s, t) => s + (d[t] ?? 0) * STAGGER_WEIGHT[t], 0);
}

export function scaleDamage(d: Damage, k: number): Damage {
  const out: Damage = {};
  for (const t of DAMAGE_TYPES) if (d[t]) out[t] = (d[t] as number) * k;
  return out;
}

export const BLOCK_STAMINA_BASE = 10;
export const BLOCK_STAMINA_PER_DAMAGE = 0.5;
/** Raise block this long before a hit lands to parry it. */
export const PARRY_WINDOW = 0.25;

export interface DefenseState {
  blocking: boolean;
  /** Block was raised within PARRY_WINDOW of the hit. */
  parrying: boolean;
  dodging: boolean;
  stamina: number;
  blockPower: number;
  parryBonus: number;
  armor: number;
  /** Blocking skill discount on block stamina (1 = no discount). */
  blockStaminaMult: number;
}

export type DefenseOutcome = 'dodged' | 'parried' | 'blocked' | 'guard_break' | 'hit';

export function incomingDamage(raw: Damage, s: DefenseState): { damage: number; staminaCost: number; outcome: DefenseOutcome } {
  const total = totalDamage(raw);
  if (s.dodging) return { damage: 0, staminaCost: 0, outcome: 'dodged' };
  if (!s.blocking) return { damage: applyArmor(total, s.armor), staminaCost: 0, outcome: 'hit' };
  const cost = (BLOCK_STAMINA_BASE + total * BLOCK_STAMINA_PER_DAMAGE) * s.blockStaminaMult;
  if (s.stamina < cost) return { damage: applyArmor(total, s.armor), staminaCost: s.stamina, outcome: 'guard_break' };
  if (s.parrying && s.blockPower * s.parryBonus >= total) return { damage: 0, staminaCost: cost * 0.5, outcome: 'parried' };
  return { damage: applyArmor(applyArmor(total, s.blockPower), s.armor), staminaCost: cost, outcome: 'blocked' };
}
