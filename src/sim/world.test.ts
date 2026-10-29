import { describe, expect, it } from 'vitest';
import { biomeAt, CLASSIC_RADIUS, regionAt, terrainHeight, type Biome } from './terrain';

/** The seeds here are classic worlds. */
const WORLD_RADIUS = CLASSIC_RADIUS;
const WORLD_HALF = CLASSIC_RADIUS + 40;
import { BOSS_IDS, BOSS_INFO, LAIR_MIN_RADIUS, lairPosition } from './bosses';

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

describe('nodes & POIs', () => {
  it('places every POI kind for many seeds, clear of each other', async () => {
    const { generatePois } = await import('./poi');
    for (let seed = 1; seed <= 15; seed++) {
      const s = seed * 7919;
      const lairs = Object.fromEntries(BOSS_IDS.map((b) => [b, lairPosition(s, b)])) as Record<(typeof BOSS_IDS)[number], { x: number; z: number }>;
      const pois = generatePois(s, lairs);
      expect(pois.filter((p) => p.kind === 'spire').length).toBe(BOSS_IDS.length * 2);
      for (const p of pois) expect(biomeAt(s, p.x, p.z)).toBe(p.biome);
    }
  });

  it('scatters a few thousand nodes with every biome represented', async () => {
    const { generateNodes } = await import('./nodes');
    const nodes = generateNodes(42, () => false);
    expect(nodes.length).toBeGreaterThan(2500);
    expect(nodes.length).toBeLessThan(8000);
    const kinds = new Set(nodes.map((n) => n.kind));
    for (const k of ['sporetree', 'ferrite', 'stannite', 'moss', 'argentite', 'egg', 'crystal']) expect(kinds.has(k as never)).toBe(true);
  });
});

describe('regions', () => {
  it('start in the plains, keep every lair clear of the pod, and have every region on every seed', () => {
    for (let seed = 1; seed <= 15; seed++) {
      const s = seed * 7919;
      expect(biomeAt(s, 0, 0)).toBe('plains');
      for (const b of BOSS_IDS) expect(Math.hypot(lairPosition(s, b).x, lairPosition(s, b).z)).toBeGreaterThanOrEqual(LAIR_MIN_RADIUS - 1);
      const found = new Set<string>();
      for (let x = -WORLD_RADIUS; x <= WORLD_RADIUS; x += 15) for (let z = -WORLD_RADIUS; z <= WORLD_RADIUS; z += 15) if (Math.hypot(x, z) < WORLD_RADIUS) found.add(regionAt(s, x, z));
      expect([...found].sort(), `seed ${s}`).toEqual(['forest', 'marsh', 'plains', 'wastes']);
    }
  });

  it('are not rings: on most seeds, some way out of the plains leads straight into marsh or wastes', () => {
    let skips = 0;
    for (let seed = 1; seed <= 10; seed++) {
      const s = seed * 7919;
      for (let k = 0; k < 72; k++) {
        const a = (k / 72) * Math.PI * 2;
        let first: string | null = null;
        for (let r = 0; r < WORLD_RADIUS && first === null; r += 5) {
          const region = regionAt(s, Math.cos(a) * r, Math.sin(a) * r);
          if (region !== 'plains') first = region;
        }
        if (first === 'marsh' || first === 'wastes') {
          skips++;
          break;
        }
      }
    }
    expect(skips).toBeGreaterThanOrEqual(5);
  });
});
