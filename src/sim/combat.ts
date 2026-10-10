// Damage the player takes after block / dodge. Pure.

/** Fraction of damage that gets through a successful block. */
export const BLOCK_PASS = 0.25;
/** Stamina a block costs per point of raw damage. */
export const BLOCK_STAMINA_PER_DAMAGE = 0.8;

export interface DefenseState {
  blocking: boolean;
  dodging: boolean;
  stamina: number;
}

export function incomingDamage(raw: number, s: DefenseState): { damage: number; staminaCost: number; outcome: 'dodged' | 'blocked' | 'guard_break' | 'hit' } {
  if (s.dodging) return { damage: 0, staminaCost: 0, outcome: 'dodged' };
  if (!s.blocking) return { damage: raw, staminaCost: 0, outcome: 'hit' };
  const cost = raw * BLOCK_STAMINA_PER_DAMAGE;
  if (s.stamina >= cost) return { damage: raw * BLOCK_PASS, staminaCost: cost, outcome: 'blocked' };
  return { damage: raw, staminaCost: s.stamina, outcome: 'guard_break' };
}
