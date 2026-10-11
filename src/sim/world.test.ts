import { describe, expect, it } from 'vitest';
import { biomeAt, terrainHeight, WORLD_HALF, type Biome } from './terrain';
import { BOSS_IDS, BOSS_INFO, lairPosition } from './bosses';

describe('world v2', () => {
  it('places every lair in its biome for many seeds', () => {
    for (let seed = 1; seed <= 40; seed++) {
      for (const b of BOSS_IDS) {
        const p = lairPosition(seed * 7919, b);
        expect(biomeAt(seed * 7919, p.x, p.z)).toBe(BOSS_INFO[b].biome);
      }
    }
  });

  it('has all biomes in a sensible share of the map', () => {
    const counts: Record<Biome, number> = { plains: 0, forest: 0, marsh: 0, frost: 0, wastes: 0, edge: 0 };
    let n = 0;
    for (let x = -WORLD_HALF; x < WORLD_HALF; x += 10) {
      for (let z = -WORLD_HALF; z < WORLD_HALF; z += 10) {
        counts[biomeAt(42, x, z)]++;
        n++;
      }
    }
    for (const b of ['plains', 'forest', 'marsh', 'frost', 'wastes'] as Biome[]) expect(counts[b] / n).toBeGreaterThan(0.03);
  });

  it('keeps the crash site flat', () => {
    expect(Math.abs(terrainHeight(5, 3, 4))).toBeLessThan(1e-9);
  });
});
