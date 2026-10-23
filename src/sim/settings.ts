// Player settings, persisted separately from the world save. Input is untrusted. Pure.

export interface Settings {
  sensitivity: number;
  invertY: boolean;
  volume: number;
  fov: number;
  /** Ambient occlusion and bloom: the slow part of rendering, off for weak GPUs. */
  effects: boolean;
}

export const DEFAULT_SETTINGS: Settings = { sensitivity: 1, invertY: false, volume: 0.7, fov: 65, effects: true };

const RANGES = { sensitivity: [0.2, 3], volume: [0, 1], fov: [50, 90] } as const;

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
  for (const key of ['sensitivity', 'volume', 'fov'] as const) {
    const v = o[key];
    if (typeof v === 'number' && Number.isFinite(v)) settings[key] = Math.min(RANGES[key][1], Math.max(RANGES[key][0], v));
  }
  if (typeof o.invertY === 'boolean') settings.invertY = o.invertY;
  if (typeof o.effects === 'boolean') settings.effects = o.effects;
  return { settings, error: null };
}
