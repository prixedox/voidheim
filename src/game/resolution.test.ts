import { describe, expect, it } from 'vitest';
import { ResolutionGovernor } from './resolution';

/** Run `seconds` of frames at `fps`; returns how many times the scale changed. */
function run(g: ResolutionGovernor, fps: number, seconds: number): number {
  let changes = 0;
  for (let i = 0; i < fps * seconds; i++) if (g.frame(1 / fps)) changes++;
  return changes;
}

describe('ResolutionGovernor', () => {
  it('drops the scale while frames run slow, never below its floor', () => {
    const g = new ResolutionGovernor(0.5, 1, 60);
    run(g, 40, 2);
    expect(g.scale).toBeLessThan(1);
    run(g, 20, 30);
    expect(g.scale).toBe(0.5);
  });

  it('climbs back slowly at the target, but not into a scale that just failed', () => {
    const g = new ResolutionGovernor(0.5, 1, 60);
    run(g, 40, 1);
    const dropped = g.scale;
    // Holding 60 fps after the drop: it edges up, but full scale failed, so it stays below that.
    run(g, 60, 20);
    expect(g.scale).toBeGreaterThan(dropped);
    expect(g.scale).toBeLessThan(1);
    // Once the failure is old, full scale is tried again.
    run(g, 60, 20);
    expect(g.scale).toBe(1);
  });

  it('stays put in the band between too slow and on target', () => {
    const g = new ResolutionGovernor(0.5, 1, 60);
    expect(run(g, 56, 30)).toBe(0);
    expect(g.scale).toBe(1);
  });
});
