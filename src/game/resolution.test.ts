import { describe, expect, it } from 'vitest';
import { ResolutionGovernor } from './resolution';

/** Run `seconds` of frames at `fps`; returns how many times the scale changed. */
function run(g: ResolutionGovernor, fps: number, seconds: number): number {
  let changes = 0;
  for (let i = 0; i < fps * seconds; i++) if (g.frame(1 / fps)) changes++;
  return changes;
}

describe('ResolutionGovernor', () => {
  it('ignores the hitches of the first seconds', () => {
    const g = new ResolutionGovernor(0.5, 1, 60);
    expect(run(g, 10, 3)).toBe(0);
    expect(g.scale).toBe(1);
  });

  it('drops the scale while frames run slow, never below its floor', () => {
    const g = new ResolutionGovernor(0.5, 1, 60);
    run(g, 60, 5);
    run(g, 40, 2);
    expect(g.scale).toBeLessThan(1);
    run(g, 20, 30);
    expect(g.scale).toBe(0.5);
  });

  it('climbs straight back with plenty of room', () => {
    const g = new ResolutionGovernor(0.5, 1, 60);
    run(g, 60, 5);
    run(g, 20, 10);
    expect(g.scale).toBe(0.5);
    // Twice the target: a step up every second, back to full scale well within ten seconds.
    run(g, 120, 10);
    expect(g.scale).toBe(1);
  });

  it("doesn't climb back into a scale that failed right after climbing to it", () => {
    const g = new ResolutionGovernor(0.5, 1, 60);
    run(g, 60, 5);
    run(g, 40, 1);
    const low = g.scale;
    // Exactly at the target (a capped display): it tries one step up after a while…
    run(g, 60, 6);
    const tried = g.scale;
    expect(tried).toBeGreaterThan(low);
    // …which is too much, so it drops back and stays there instead of swinging.
    run(g, 40, 1);
    expect(g.scale).toBeLessThan(tried);
    // It may edge up again, but never back to the scale that just failed.
    for (let i = 0; i < 20; i++) {
      run(g, 60, 1);
      expect(g.scale).toBeLessThan(tried);
    }
    // Once the failure is old, it tries again.
    run(g, 60, 20);
    expect(g.scale).toBeGreaterThanOrEqual(tried);
  });

  it('stays put in the band between too slow and on target', () => {
    const g = new ResolutionGovernor(0.5, 1, 60);
    expect(run(g, 56, 30)).toBe(0);
    expect(g.scale).toBe(1);
  });
});
