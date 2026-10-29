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

/** The colours that carry meaning: bars, telegraphs, held ground. Everything else keeps its ink. */
export interface Signals {
  health: number;
  stamina: number;
  oxygen: number;
  /** Attack telegraphs (which also carry a shape: teeth pointing in). */
  danger: number;
  accent: number;
  accent2: number;
  /** Held ground: the terrain's colour multiplier and lift, the ground cover, and the map overlay. */
  heldTint: [number, number, number];
  heldLift: [number, number, number];
  heldCover: [number, number, number];
  heldMap: string;
}

// Alternatives draw on the Okabe-Ito set, chosen to stay apart for each kind of colour blindness.
export const SIGNALS: Record<'standard' | 'red_green' | 'blue_yellow', Signals> = {
  standard: {
    health: P.alarm, stamina: P.sun, oxygen: P.mint, danger: P.alarm, accent: P.signal, accent2: P.mint,
    heldTint: [0.72, 1.1, 0.86], heldLift: [0, 0.035, 0.02], heldCover: [0.04, 0.16, 0.06], heldMap: 'rgba(80, 220, 120, 0.35)',
  },
  // Red and green look alike: health goes vermilion, oxygen sky blue, held ground turns blue rather than green.
  red_green: {
    health: 0xd55e00, stamina: 0xf0e442, oxygen: 0x56b4e9, danger: 0xd55e00, accent: 0xe69f00, accent2: 0x56b4e9,
    heldTint: [0.78, 0.95, 1.2], heldLift: [0, 0.01, 0.045], heldCover: [0.035, 0.09, 0.13], heldMap: 'rgba(86, 180, 233, 0.4)',
  },
  // Blue and yellow look alike: stamina goes pink, oxygen bluish green, telegraphs vermilion.
  blue_yellow: {
    health: 0xd55e00, stamina: 0xcc79a7, oxygen: 0x009e73, danger: 0xe8384f, accent: 0xe8384f, accent2: 0x009e73,
    heldTint: [0.72, 1.1, 0.86], heldLift: [0, 0.035, 0.02], heldCover: [0.04, 0.16, 0.06], heldMap: 'rgba(80, 220, 120, 0.35)',
  },
};

/** The palette in use; read when something meaningful is coloured. Set from the settings. */
export let signals: Signals = SIGNALS.standard;

export function setSignals(name: keyof typeof SIGNALS): void {
  signals = SIGNALS[name];
}
