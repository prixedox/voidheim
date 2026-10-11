import { describe, expect, it } from 'vitest';
import {
  applyBrush, blocksClimb, BRUSH_RADIUS, CHUNK_CELLS, CHUNKS, decodeEdits, deltaAt, EDIT_STEP, editedChunks, encodeEdits,
  isEdited, isPaved, MAX_DELTA, NO_EDITS, type BrushInput, type TerrainEdits,
} from './terraform';
import { WORLD_HALF } from './terrain';

const flat = (mode: BrushInput['mode'], x = 10, z = 10, target = 0): BrushInput => ({ mode, x, z, target, base: () => 0, blocked: () => false });
const repeat = (e: TerrainEdits, n: number, input: BrushInput) => {
  for (let i = 0; i < n; i++) e = applyBrush(e, input).edits;
  return e;
};

describe('terraform', () => {
  it('digs a hole with a wall at the brush rim, and nothing outside it', () => {
    const e = repeat(NO_EDITS, 4, flat('dig'));
    expect(deltaAt(e, 10, 10)).toBeCloseTo(-2);
    expect(deltaAt(e, 10 + BRUSH_RADIUS + EDIT_STEP * 1.5, 10)).toBe(0);
    // Over the rim the ground climbs ~2 m within one grid cell: a wall. One dig alone stays walkable.
    const inner = deltaAt(e, 10.75, 10);
    const outer = deltaAt(e, 11.75, 10);
    expect(blocksClimb(inner, outer, 1, isEdited(e, 10.75, 10))).toBe(true);
    const shallow = applyBrush(NO_EDITS, flat('dig')).edits;
    expect(blocksClimb(deltaAt(shallow, 10.75, 10), deltaAt(shallow, 11.75, 10), 1, true)).toBe(false);
  });

  it('raise clamps at the max; level pulls toward the target; pave marks the centre', () => {
    const high = repeat(NO_EDITS, 20, flat('raise'));
    expect(deltaAt(high, 10, 10)).toBe(MAX_DELTA);
    const levelled = applyBrush(high, flat('level', 10, 10, 1)).edits;
    expect(deltaAt(levelled, 10, 10)).toBeCloseTo(1);
    const paved = applyBrush(NO_EDITS, flat('pave')).edits;
    expect(isPaved(paved, 10, 10)).toBe(true);
    expect(isPaved(paved, 10 + BRUSH_RADIUS + 1, 10)).toBe(false);
    expect(paved.delta.size).toBe(0);
  });

  it('levelling back to the base clears the middle and drops zeroed entries; the input is not mutated', () => {
    const dug = applyBrush(NO_EDITS, flat('dig')).edits;
    const size = dug.delta.size;
    const back = applyBrush(dug, flat('level', 10, 10, 0)).edits;
    expect(deltaAt(back, 10, 10)).toBe(0);
    expect(back.delta.size).toBeLessThan(size);
    expect(dug.delta.size).toBe(size);
    expect(NO_EDITS.delta.size).toBe(0);
  });

  it('skips blocked vertices (acid)', () => {
    const r = applyBrush(NO_EDITS, { ...flat('dig'), blocked: () => true });
    expect(r.changed).toBe(0);
    expect(r.edits.delta.size).toBe(0);
  });

  it('reports touched chunks, including the neighbour across a border', () => {
    const borderX = -WORLD_HALF + CHUNK_CELLS * EDIT_STEP * 5;
    const r = applyBrush(NO_EDITS, flat('dig', borderX, 0));
    const cols = new Set(r.chunks.map((c) => c % CHUNKS));
    expect(cols).toEqual(new Set([4, 5]));
    expect(editedChunks(r.edits)).toEqual(new Set(r.chunks));
  });

  it('round-trips through the save format and rejects junk', () => {
    const e = applyBrush(repeat(NO_EDITS, 3, flat('dig')), flat('pave', 30, -20)).edits;
    const back = decodeEdits(JSON.parse(JSON.stringify(encodeEdits(e))));
    expect([...back.delta]).toEqual([...e.delta]);
    expect([...back.paved]).toEqual([...e.paved]);
    expect(() => decodeEdits({ d: [1], p: [] })).toThrow(/pairs/);
    expect(() => decodeEdits({ d: [-5, 3], p: [] })).toThrow(/bad entry/);
    expect(() => decodeEdits({ d: [5, 9999], p: [] })).toThrow(/bad entry/);
  });

  it('natural slopes never count as walls', () => {
    expect(blocksClimb(0, 5, 1, false)).toBe(false);
    expect(blocksClimb(0, 1, 1, true)).toBe(false);
  });
});
