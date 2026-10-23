// Skills level up with use and decay on death (Valheim rules). Pure.

export const SKILLS = {
  blades: 'Blades',
  clubs: 'Clubs',
  spears: 'Spears',
  ranged: 'Ranged',
  blocking: 'Blocking',
  mining: 'Mining',
  chopping: 'Chopping',
  running: 'Running',
  jumping: 'Jumping',
  knives: 'Knives',
  polearms: 'Polearms',
  axes: 'Axes',
  fists: 'Fists',
  sneak: 'Sneak',
} as const;

export type SkillId = keyof typeof SKILLS;
export const SKILL_IDS = Object.keys(SKILLS) as SkillId[];
/** Level is a float: the integer part is the level, the fraction is progress to the next. */
export type Skills = Record<SkillId, number>;

export const MAX_SKILL = 100;
export const DEATH_SKILL_LOSS = 0.05;

export function newSkills(): Skills {
  return Object.fromEntries(SKILL_IDS.map((s) => [s, 0])) as Skills;
}

/** XP needed to go from level `l` to `l + 1`. */
export function xpForLevel(l: number): number {
  return Math.pow(l + 1, 1.5) * 0.5 + 0.5;
}

/** Add `xp` to a skill, carrying across level boundaries. */
export function raiseSkill(skills: Skills, id: SkillId, xp: number): Skills {
  if (xp < 0) throw new Error(`raiseSkill: negative xp ${xp} for ${id}`);
  let level = skills[id];
  let left = xp;
  while (left > 0 && level < MAX_SKILL) {
    const whole = Math.floor(level);
    const need = xpForLevel(whole) * (1 - (level - whole));
    if (left < need) {
      level += left / xpForLevel(whole);
      left = 0;
    } else {
      level = whole + 1;
      left -= need;
    }
  }
  return { ...skills, [id]: Math.min(MAX_SKILL, level) };
}

export function loseOnDeath(skills: Skills): Skills {
  return Object.fromEntries(SKILL_IDS.map((s) => [s, skills[s] * (1 - DEATH_SKILL_LOSS)])) as Skills;
}

/** 0..1 */
export function skillFactor(skills: Skills, id: SkillId): number {
  return Math.min(MAX_SKILL, skills[id]) / MAX_SKILL;
}

/** Damage (and harvest power) multiplier: 80 % untrained, 120 % mastered. */
export function damageMultiplier(skills: Skills, id: SkillId): number {
  return 0.8 + 0.4 * skillFactor(skills, id);
}

/** Stamina cost multiplier for actions governed by this skill: a third cheaper when mastered. */
export function staminaMultiplier(skills: Skills, id: SkillId): number {
  return 1 - 0.33 * skillFactor(skills, id);
}
