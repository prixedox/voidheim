// "Riso Nebula" palette: every colour in the game comes from this short list of inks (see docs/art-direction.md).
export const P = {
  night: 0x0b0a1c,
  ink: 0x15112b,
  plum: 0x2e2257,
  violet: 0x5a3fa0,
  lavender: 0x9b87f5,
  slate: 0x8c90b5,
  peach: 0xffb49a,
  coral: 0xff6b5b,
  alarm: 0xff3b5c,
  signal: 0xff9f1c,
  sun: 0xffd23f,
  cream: 0xf4ebdc,
  bone: 0xe3d3b5,
  mint: 0x3ff5c0,
  acid: 0xc9f24b,
  teal: 0x1f6e6b,
  sage: 0x6fa58c,
  ochre: 0xe6a55a,
  rust: 0xb44f2c,
  ice: 0xcfeaff,
  glacier: 0x7a93e0,
  crystal: 0xc47bff,
  magenta: 0xf2479a,
} as const;

/** Sky gradient stops (zenith, horizon) for each part of the day; fog takes the horizon colour. */
export const SKY = {
  day: { zenith: P.violet, horizon: P.peach },
  dusk: { zenith: P.plum, horizon: P.coral },
  night: { zenith: P.night, horizon: P.plum },
} as const;

/** Each boss's signature ink: altar beacon, map marker and compass diamond. */
export const BOSS_INK = { brood_mother: P.signal, elder: P.magenta, leviathan: P.acid, wyrm: P.ice, queen: P.crystal } as const;

/** CSS hex string for a palette colour. */
export const css = (hex: number): string => `#${hex.toString(16).padStart(6, '0')}`;

/** 0..255 channels for canvas pixel work. */
export const rgb = (hex: number): [number, number, number] => [(hex >> 16) & 255, (hex >> 8) & 255, hex & 255];
