// Player settings, persisted separately from the world save. Input is untrusted. Pure.

/** Everything a key can be bound to. Build-mode keys, the hotbar digits and Esc stay fixed. */
export const ACTIONS = {
  forward: 'Move forward',
  back: 'Move back',
  left: 'Move left',
  right: 'Move right',
  sprint: 'Sprint',
  jump: 'Jump / jetpack',
  dodge: 'Dodge / dash',
  crouch: 'Crouch',
  interact: 'Interact',
  alt: 'Alternate use (hold)',
  inventory: 'Inventory',
  skills: 'Skills',
  journal: 'Field journal',
  map: 'Map',
  medkit: 'Medkit',
  heavy: 'Heavy attack',
  build: 'Build mode',
  terraform: 'Terraformer mode',
  scan: 'Scan',
  grapple: 'Grapple',
} as const;
export type Action = keyof typeof ACTIONS;
export const ACTION_IDS = Object.keys(ACTIONS) as Action[];
export type Bindings = Record<Action, string>;

export const DEFAULT_BINDINGS: Bindings = {
  forward: 'KeyW', back: 'KeyS', left: 'KeyA', right: 'KeyD', sprint: 'ShiftLeft', jump: 'Space', dodge: 'KeyF',
  crouch: 'ControlLeft', interact: 'KeyE', alt: 'ShiftLeft', inventory: 'Tab', skills: 'KeyK', journal: 'KeyJ', map: 'KeyM', medkit: 'KeyQ',
  heavy: 'KeyG', build: 'KeyB', terraform: 'KeyT', scan: 'KeyC', grapple: 'KeyR',
};

/** Keys that can't be bound: Esc pauses, the digits pick hotbar gear. */
export function bindable(code: string): boolean {
  return code !== 'Escape' && !/^Digit\d$/.test(code) && /^[A-Za-z0-9]+$/.test(code);
}

/** Bind `code` to `action`; an action that had it gets the old key back, so nothing is left unbound. */
export function rebind(b: Bindings, action: Action, code: string): Bindings {
  if (!bindable(code)) throw new Error(`${code} can't be bound`);
  const out = { ...b, [action]: code };
  for (const other of ACTION_IDS) {
    // Sprint and alternate-use share Shift by default; other clashes swap.
    if (other !== action && out[other] === code && !(new Set([action, other]).has('sprint') && new Set([action, other]).has('alt'))) out[other] = b[action];
  }
  return out;
}

export type Quality = 'low' | 'medium' | 'high';
/** Colours for the signals that matter: standard, or safe for red-green or blue-yellow colour blindness. */
export type PaletteName = 'standard' | 'red_green' | 'blue_yellow';
export const PALETTES: readonly PaletteName[] = ['standard', 'red_green', 'blue_yellow'];
export const QUALITIES: readonly Quality[] = ['low', 'medium', 'high'];

export interface Settings {
  sensitivity: number;
  invertY: boolean;
  volume: number;
  music: number;
  fov: number;
  /** Graphics preset: which effects run, how far you see, how dense the ground cover is. */
  quality: Quality;
  /** Frames per second in a corner, to check a preset holds its frame rate. */
  showFps: boolean;
  palette: PaletteName;
  /** HUD and panel size. */
  uiScale: number;
  keys: Bindings;
}

export const DEFAULT_SETTINGS: Settings = { sensitivity: 1, invertY: false, volume: 0.7, music: 0.5, fov: 65, quality: 'medium', showFps: false, palette: 'standard', uiScale: 1, keys: { ...DEFAULT_BINDINGS } };

const RANGES = { sensitivity: [0.2, 3], volume: [0, 1], music: [0, 1], fov: [50, 90], uiScale: [0.8, 1.5] } as const;

export function parseSettings(json: string | null): { settings: Settings; error: string | null } {
  if (json === null) return { settings: { ...DEFAULT_SETTINGS }, error: null };
  let raw: unknown;
  try {
    raw = JSON.parse(json);
  } catch (err) {
    return { settings: { ...DEFAULT_SETTINGS }, error: `settings are not valid JSON (${(err as Error).message}); using defaults` };
  }
  if (typeof raw !== 'object' || raw === null || Array.isArray(raw)) {
    return { settings: { ...DEFAULT_SETTINGS }, error: 'settings are not an object; using defaults' };
  }
  const o = raw as Record<string, unknown>;
  const settings = { ...DEFAULT_SETTINGS };
  for (const key of ['sensitivity', 'volume', 'music', 'fov', 'uiScale'] as const) {
    const v = o[key];
    if (typeof v === 'number' && Number.isFinite(v)) settings[key] = Math.min(RANGES[key][1], Math.max(RANGES[key][0], v));
  }
  if (typeof o.invertY === 'boolean') settings.invertY = o.invertY;
  if (typeof o.showFps === 'boolean') settings.showFps = o.showFps;
  if (PALETTES.includes(o.palette as PaletteName)) settings.palette = o.palette as PaletteName;
  if (QUALITIES.includes(o.quality as Quality)) settings.quality = o.quality as Quality;
  // Before presets there was one switch for the post effects: off meant the weakest GPUs.
  else if (o.effects === false) settings.quality = 'low';
  // Bindings: keep each valid one; anything missing or odd falls back to its default.
  if (typeof o.keys === 'object' && o.keys !== null && !Array.isArray(o.keys)) {
    const keys = { ...DEFAULT_BINDINGS };
    for (const a of ACTION_IDS) {
      const v = (o.keys as Record<string, unknown>)[a];
      if (typeof v === 'string' && bindable(v)) keys[a] = v;
    }
    settings.keys = keys;
  }
  return { settings, error: null };
}
