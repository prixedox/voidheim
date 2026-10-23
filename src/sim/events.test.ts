import { describe, expect, it } from 'vitest';
import { eventFor, eventProgress, EVENTS, noiseOf, SWARM_NOISE, type EventKind } from './events';
import { parseSave } from './save';
import good from './save.test.fixture';

describe('space events', () => {
  it('are fixed by seed and day, quiet at first, and every kind turns up', () => {
    expect(eventFor(7, 0)).toBeNull();
    expect(eventFor(7, 1)).toBeNull();
    expect(eventFor(7, 40)).toBe(eventFor(7, 40));
    const seen = new Map<EventKind | null, number>();
    for (let d = 2; d < 2002; d++) {
      const e = eventFor(7, d);
      seen.set(e, (seen.get(e) ?? 0) + 1);
    }
    for (const k of Object.keys(EVENTS) as EventKind[]) expect(seen.get(k) ?? 0, k).toBeGreaterThan(60);
    // Roughly half the days are quiet.
    expect(seen.get(null)).toBeGreaterThan(800);
    expect(seen.get(null)).toBeLessThan(1000);
  });

  it('run inside their window of the day', () => {
    expect(eventProgress('flare', 0.49)).toBeNull();
    expect(eventProgress('flare', 0.5)).toBe(0);
    expect(eventProgress('flare', 0.525)).toBeCloseTo(0.5);
    expect(eventProgress('flare', 0.55)).toBeNull();
  });

  it('swarms need a noisy base: a smelter and a burner are enough, a quiet hab is not', () => {
    expect(noiseOf(['generator', 'lab', 'bed'])).toBeLessThan(SWARM_NOISE);
    expect(noiseOf(['smelter', 'biomass_burner', 'generator'])).toBeGreaterThanOrEqual(SWARM_NOISE);
  });

  it('meteorites are saved; saves from before showers have none', () => {
    expect(parseSave(JSON.stringify(good)).world.meteorites).toEqual(good.world.meteorites);
    const { meteorites: _, ...older } = good.world;
    expect(parseSave(JSON.stringify({ ...good, world: older })).world.meteorites).toEqual([]);
    expect(() => parseSave(JSON.stringify({ ...good, world: { ...good.world, meteorites: [{ id: 1, x: 0, z: 0, hp: 999 }] } }))).toThrow(/meteorites\[0\]\.hp/);
  });
});

describe('weapon heat', () => {
  it('builds per shot, overheats at the limit, and vents down before firing again', async () => {
    const { coldHeat, coolHeat, fireHeat, HEAT_MAX, VENT_DONE, COOL_RATE } = await import('./heat');
    let h = coldHeat();
    for (let i = 0; i < 9; i++) h = fireHeat(h, 11) ?? h;
    expect(h).toEqual({ value: 99, venting: false });
    h = fireHeat(h, 11) as NonNullable<ReturnType<typeof fireHeat>>;
    expect(h).toEqual({ value: HEAT_MAX, venting: true });
    expect(fireHeat(h, 11)).toBeNull();
    h = coolHeat(h, (HEAT_MAX - VENT_DONE - 1) / COOL_RATE);
    expect(h.venting).toBe(true);
    h = coolHeat(h, 2 / COOL_RATE);
    expect(h.venting).toBe(false);
    expect(fireHeat(h, 11)).not.toBeNull();
  });
});
