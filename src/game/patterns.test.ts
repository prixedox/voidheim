import { describe, expect, it } from 'vitest';
import * as patterns from './patterns';

describe('printed patterns', () => {
  const all = Object.entries(patterns) as [string, patterns.Pattern][];

  it('tile seamlessly and keep ink and height in range', () => {
    for (const [name, p] of all) {
      for (let i = 0; i < 64; i++) {
        const t = i / 64;
        for (const [a, b] of [[p(0, t), p(1, t)], [p(t, 0), p(t, 1)]]) {
          expect(a.h, `${name} seam height at ${t}`).toBeCloseTo(b.h, 9);
          expect(a.ink, `${name} seam ink at ${t}`).toBeCloseTo(b.ink, 9);
        }
        const s = p(t, ((i * 37) % 64) / 64);
        expect(s.ink, `${name} ink`).toBeGreaterThanOrEqual(0);
        expect(s.ink, `${name} ink`).toBeLessThanOrEqual(1.0001);
        expect(Number.isFinite(s.h), `${name} h`).toBe(true);
      }
    }
  });

  it('actually print something: every pattern has both paper and ink', () => {
    for (const [name, p] of all) {
      let min = 1;
      let max = 0;
      for (let y = 0; y < 64; y++) for (let x = 0; x < 64; x++) {
        const { ink } = p(x / 64, y / 64);
        min = Math.min(min, ink);
        max = Math.max(max, ink);
      }
      expect(max - min, `${name} contrast`).toBeGreaterThan(0.2);
    }
  });
});
