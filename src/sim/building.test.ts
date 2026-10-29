import { describe, expect, it } from 'vitest';
import { CATEGORY_ORDER, comfortLevel, computeSupport, isRoof, MIN_SUPPORT, onEdge, PIECE_DEFS, PIECE_KINDS, pieceFootprint, ROOF_STEEP_RISE, samePlacement, slopeHeightAt, snapPiece, WALL_HEIGHT, type PieceKind, type SupportNode, pieceHeight, ROOF_RISE } from './build';
import { fireTurret, loadTurret, turretAmmo, TURRET_MAX_AMMO } from './stations';

/** A row of floors hanging off one grounded wall, all of `floor` kind; returns each floor's support. */
const span = (wall: PieceKind, floor: PieceKind, n: number) => {
  const nodes: SupportNode[] = [{ piece: { kind: wall, x: 1, z: 0, rot: 0 }, y: 0, grounded: true }];
  for (let i = 0; i < n; i++) nodes.push({ piece: { kind: floor, x: 1, z: 1 + i * 2, rot: 0 }, y: WALL_HEIGHT, grounded: false });
  return computeSupport(nodes).slice(1);
};

describe('building sets', () => {
  it('every category has pieces and every piece a category in the menu', () => {
    for (const c of CATEGORY_ORDER) expect(PIECE_KINDS.some((k) => PIECE_DEFS[k].category === c)).toBe(true);
    for (const k of PIECE_KINDS) expect(CATEGORY_ORDER).toContain(PIECE_DEFS[k].category);
  });

  it('ironite spans further than timber, timber than composite, glass least', () => {
    const reach = (wall: PieceKind, floor: PieceKind) => span(wall, floor, 12).filter((s) => s >= MIN_SUPPORT).length;
    const composite = reach('wall', 'floor');
    const timber = reach('timber_wall', 'timber_floor');
    const ironite = reach('ironite_wall', 'ironite_floor');
    const glass = reach('wall', 'glass_floor');
    expect(timber).toBeGreaterThan(composite);
    expect(ironite).toBeGreaterThan(timber);
    expect(glass).toBeLessThan(composite);
  });

  it('beams take an edge slot of their own and you walk under them', () => {
    const beam = snapPiece('timber_beam', 3, 0.1, 0);
    const wall = snapPiece('timber_wall', 3, 0.1, 0);
    expect(onEdge('timber_beam')).toBe(true);
    expect(samePlacement(beam, wall)).toBe(false);
    expect(samePlacement(beam, snapPiece('ironite_beam', 3, 0.1, 0))).toBe(true);
    expect(pieceFootprint(beam).solid).toBe(false);
  });

  it('steep roofs climb further than shallow ones and share the roof slot', () => {
    expect(isRoof('roof_steep')).toBe(true);
    expect(slopeHeightAt({ kind: 'roof_steep', x: 1, z: 1, rot: 0 }, 0, 1, 2)).toBeCloseTo(ROOF_STEEP_RISE);
    expect(samePlacement({ kind: 'roof', x: 1, z: 1, rot: 0 }, { kind: 'timber_roof_steep', x: 1, z: 1, rot: 2 })).toBe(true);
  });

  it('new comfort groups count once each', () => {
    const pieces = (['chair', 'rug', 'trophy_stand', 'armor_stand', 'lamp', 'lamp'] as PieceKind[]).map((kind, i) => ({ kind, x: i, z: 0, rot: 0 }));
    // seat, rug, display (stands share it), light (two lamps count once).
    expect(comfortLevel(pieces)).toBe(1 + 4);
  });
});

describe('turret', () => {
  it('loads up to the magazine, fires ironite first, then runs dry', () => {
    let s = loadTurret({ kind: 'turret', ammo: {} }, 'flint_bolt', 90).state;
    const more = loadTurret(s, 'ironite_bolt', 50);
    expect(more.loaded).toBe(TURRET_MAX_AMMO - 90);
    s = more.state;
    expect(fireTurret(s)?.damage).toBe(32);
    let shots = 0;
    for (let shot = fireTurret(s); shot; shot = fireTurret(s)) {
      s = shot.state;
      shots++;
    }
    expect(shots).toBe(TURRET_MAX_AMMO);
    expect(turretAmmo(s)).toBe(0);
    expect(() => loadTurret(s, 'regolith', 1)).toThrow(/don't take/);
  });
});

describe('gables', () => {
  it('stand on wall edges and rise as high as a shallow roof', () => {
    for (const k of ['gable', 'timber_gable', 'ironite_gable'] as const) {
      expect(onEdge(k)).toBe(true);
      expect(pieceHeight(k)).toBe(ROOF_RISE);
      expect(pieceFootprint({ kind: k, x: 1, z: 0, rot: 1 }).solid).toBe(true);
    }
  });
});
