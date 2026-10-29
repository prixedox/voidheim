// Low-poly mesh factories. Everything is built from primitives plus the shared surface textures.
import * as THREE from 'three';
import { P, SIGNALS, signals } from './palette';
import { BEAM_THICKNESS, GRID, PIECE_DEFS, pieceHeight, shapeOf, slopeRise, WALL_HEIGHT, type Material, type PieceKind } from '../sim/build';
import type { GearId } from '../sim/gear';
import type { NodeKind } from '../sim/nodes';
import type { CreatureKind } from '../sim/creatures';
import { propPart, sceneModel, type PropName } from './props';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { addWind } from './wind';
import { buildCreature, type CreatureAnimator, type CreatureSpec } from './creaturekit';
import { FLOOR_PLATE, HIDE, PANEL, PLANKS, ROCK, RUST, SHINGLES, STALK, STEEL, type Surface } from './textures';

// A surface's metalness map only counts when metalness is 1; plain colours stay dielectric.
const toon = (params: THREE.MeshStandardMaterialParameters) =>
  new THREE.MeshStandardMaterial({ roughness: 0.75, metalness: params.metalnessMap ? 1 : 0, ...params });
const std = (color: number, extra: THREE.MeshStandardMaterialParameters = {}) => toon({ color, ...extra });
const glow = (color: number, intensity = 1.5) => toon({ color, emissive: color, emissiveIntensity: intensity });

/** Free GPU buffers of an object built here whose materials are shared module-wide (pieces). */
export function disposeGeometry(root: THREE.Object3D): void {
  root.traverse((o) => {
    if (o instanceof THREE.Mesh) o.geometry.dispose();
  });
}

/** Free geometry and materials of an object that owns its materials (creatures, caches, rings). */
export function disposeAll(root: THREE.Object3D): void {
  root.traverse((o) => {
    if (!(o instanceof THREE.Mesh)) return;
    o.geometry.dispose();
    for (const m of Array.isArray(o.material) ? o.material : [o.material]) m.dispose();
  });
}

function mesh(geo: THREE.BufferGeometry, mat: THREE.Material, x = 0, y = 0, z = 0): THREE.Mesh {
  const m = new THREE.Mesh(geo, mat);
  m.position.set(x, y, z);
  m.castShadow = true;
  m.receiveShadow = true;
  return m;
}

// ---------- player ----------

/** Armor tint by the tier of what is worn in that slot (null = bare suit). */
export const ARMOR_TINT: Record<string, number> = {
  hide: P.peach, duralloy: P.ochre, ironite: P.slate, frost: P.ice, crystal: P.crystal,
};

// ---------- gear ----------

const GEAR_LOOK: Partial<Record<GearId, { color: number; glow?: boolean; shape: 'blade' | 'club' | 'spear' | 'pick' | 'axe' | 'caster' | 'tool' | 'polearm' | 'pistol' }>> = {
  ironite_atgeir: { color: P.slate, shape: 'polearm' },
  ironite_crossbow: { color: P.slate, shape: 'caster' },
  plasma_pistol: { color: P.mint, glow: true, shape: 'pistol' },
  beam_cutter: { color: P.signal, glow: true, shape: 'caster' },
  arc_rifle: { color: P.crystal, glow: true, shape: 'caster' },
  multitool: { color: P.slate, shape: 'tool' },
  terraformer: { color: P.mint, glow: true, shape: 'tool' },
  shard_club: { color: P.slate, shape: 'club' },
  flint_spear: { color: P.slate, shape: 'spear' },
  bolt_caster: { color: P.rust, shape: 'caster' },
  mandible_pick: { color: P.bone, shape: 'pick' },
  duralloy_axe: { color: P.ochre, shape: 'axe' },
  duralloy_pick: { color: P.ochre, shape: 'pick' },
  duralloy_blade: { color: P.ochre, shape: 'blade' },
  duralloy_mace: { color: P.ochre, shape: 'club' },
  ironite_pick: { color: P.slate, shape: 'pick' },
  ironite_sword: { color: P.slate, shape: 'blade' },
  ironite_maul: { color: P.slate, shape: 'club' },
  ironite_lance: { color: P.slate, shape: 'spear' },
  argentite_blade: { color: P.ice, glow: true, shape: 'blade' },
  argentite_pick: { color: P.ice, shape: 'pick' },
  crystal_lance: { color: P.crystal, glow: true, shape: 'spear' },
  void_blade: { color: P.violet, glow: true, shape: 'blade' },
  mycelial_maul: { color: P.magenta, glow: true, shape: 'club' },
  sentinel_harpoon: { color: P.acid, glow: true, shape: 'spear' },
  fang_blade: { color: P.ice, glow: true, shape: 'blade' },
};

export function makeGearMesh(id: GearId): THREE.Object3D {
  const g = new THREE.Group();
  if (id === 'duralloy_buckler' || id === 'tower_shield' || id === 'tyrant_aegis') {
    const tower = id !== 'duralloy_buckler';
    const shield = mesh(
      tower ? new THREE.BoxGeometry(0.8, 1.3, 0.08) : new THREE.CylinderGeometry(0.42, 0.42, 0.08, 10),
      std(id === 'tyrant_aegis' ? P.crystal : tower ? P.slate : P.ochre, { ...FLOOR_PLATE }),
    );
    if (!tower) shield.rotation.x = Math.PI / 2;
    g.add(shield);
    return g;
  }
  const look = GEAR_LOOK[id] ?? { color: 0xffffff, shape: 'tool' as const };
  const head = look.glow ? glow(look.color, 0.9) : std(look.color);
  const grip = std(P.ink);
  const handle = (len: number) => mesh(new THREE.CylinderGeometry(0.04, 0.04, len, 6), grip, 0, len / 2 - 0.1, 0);
  switch (look.shape) {
    case 'blade':
      g.add(handle(0.35), mesh(new THREE.BoxGeometry(0.08, 0.95, 0.03), head, 0, 0.75, 0), mesh(new THREE.BoxGeometry(0.28, 0.05, 0.06), grip, 0, 0.27, 0));
      break;
    case 'club':
      g.add(handle(0.8), mesh(new THREE.DodecahedronGeometry(0.2, 0), head, 0, 0.8, 0));
      break;
    case 'spear':
      g.add(handle(1.6), mesh(new THREE.ConeGeometry(0.07, 0.4, 5), head, 0, 1.65, 0));
      break;
    case 'pick': {
      g.add(handle(0.8));
      const p = mesh(new THREE.BoxGeometry(0.7, 0.08, 0.08), head, 0, 0.75, 0);
      g.add(p, mesh(new THREE.ConeGeometry(0.05, 0.2, 4), head, 0.4, 0.75, 0));
      break;
    }
    case 'axe':
      g.add(handle(0.8), mesh(new THREE.BoxGeometry(0.3, 0.25, 0.04), head, 0.15, 0.72, 0));
      break;
    case 'polearm':
      g.add(handle(1.9), mesh(new THREE.ConeGeometry(0.08, 0.6, 4), head, 0, 1.95, 0), mesh(new THREE.BoxGeometry(0.35, 0.12, 0.03), head, 0.12, 1.65, 0));
      break;
    case 'pistol':
      g.add(mesh(new THREE.BoxGeometry(0.08, 0.16, 0.08), grip, 0, 0, 0), mesh(new THREE.BoxGeometry(0.08, 0.09, 0.32), head, 0, 0.1, 0.1));
      break;
    case 'caster':
      g.add(mesh(new THREE.BoxGeometry(0.1, 0.12, 0.6), head, 0, 0.1, 0.1), mesh(new THREE.BoxGeometry(0.7, 0.05, 0.05), grip, 0, 0.12, 0.35));
      break;
    default:
      g.add(handle(0.4), mesh(new THREE.BoxGeometry(0.1, 0.8, 0.1), head, 0, 0.55, 0));
  }
  return g;
}

// ---------- resource nodes (instanced) ----------

export interface NodePart {
  geometry: THREE.BufferGeometry;
  material: THREE.Material;
  matrix: THREE.Matrix4;
  /** Takes the biome's rock tint per instance (rocks); everything else keeps its own colour. */
  tinted?: true;
  /** A lighter form drawn far away; parts without one look the same at any distance. */
  farGeometry?: THREE.BufferGeometry;
}

const part = (geometry: THREE.BufferGeometry, material: THREE.Material, x = 0, y = 0, z = 0, rx = 0, ry = 0, rz = 0, s = 1): NodePart => ({
  geometry, material,
  matrix: new THREE.Matrix4().compose(new THREE.Vector3(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(rx, ry, rz)), new THREE.Vector3(s, s, s)),
});

// Fungal caps: a waxy skin (leather normal map) with a faint bioluminescent glow from within.
const capMat = (color: number, glowColor: number) =>
  new THREE.MeshStandardMaterial({ color, roughness: 0.55, normalMap: HIDE.normalMap, emissive: glowColor, emissiveIntensity: 0.18 });

// Fungi, leaves and pods sway in the wind (see wind.ts): tall trees bend more, but slowly from a stiff root.
const nodeMats = {
  stalk: addWind(std(0xb9aec4, { ...STALK }), 3.5, 0.18),
  cap: addWind(capMat(0xc46f58, 0x7a2a10), 3.5, 0.18),
  treeStalk: addWind(std(0x9a8aa8, { ...STALK }), 11, 0.45),
  treeCap: addWind(capMat(0x8a3f78, 0x5a1050), 11, 0.45),
  gills: addWind(std(0x3a2a35, { roughness: 0.9, side: THREE.DoubleSide }), 8, 0.35),
  frostcap: addWind(capMat(0xbfe2ff, 0x2a6aa0), 0.6, 0.04),
  rock: std(0xffffff, { ...ROCK }),
  vein: (c: number) => glow(c, 1.2),
  crystal: toon({ color: P.crystal, emissive: P.magenta, emissiveIntensity: 1.4, transparent: true, opacity: 0.85 }),
  leaf: addWind(std(P.teal), 1, 0.12),
  berry: addWind(glow(P.mint, 1.2), 1, 0.12),
  pod: addWind(glow(P.magenta, 0.8), 0.7, 0.1),
  moss: std(P.sage),
  tuber: std(P.ochre),
  salvage: std(P.rust, { ...RUST }),
  egg: std(P.ice),
  bone: std(P.bone, { ...ROCK }),
  obsidian: std(0x1a1622, { roughness: 0.12, metalness: 0.1 }),
};

let fern: THREE.Material | null = null;
/** The fern's own textures, tinted toward oxygen-mint with a faint glow. Built on first use (after loading). */
function fernMaterial(): THREE.Material {
  if (fern) return fern;
  const m = (propPart('fern_02', 1).material as THREE.MeshStandardMaterial).clone();
  m.color.setRGB(0.55, 1, 0.85);
  m.emissive.setHex(P.mint);
  m.emissiveIntensity = 0.12;
  fern = addWind(m, 1.6, 0.16);
  return m;
}

/** Far rocks: 80 triangles instead of 500. */
const FAR_ROCK_DETAIL = 1;

/** A generated prop as a node part. */
function prop(name: PropName, size: number, tinted = false): NodePart {
  const { geometry, material } = propPart(name, size);
  const farGeometry = name === 'fern_02' ? undefined : propPart(name, size, FAR_ROCK_DETAIL).geometry;
  return { geometry, material, matrix: new THREE.Matrix4(), farGeometry, ...(tinted ? { tinted: true as const } : {}) };
}

/** A giant fungus: a gently flared stalk, a domed cap with a lip, and dark gills underneath. */
function mushroom(height: number, radius: number, capRadius: number, capHeight: number, stalkMat: THREE.Material, capMaterial: THREE.Material): NodePart[] {
  // Far away the same shapes with a third of the segments: forests are hundreds of these.
  const shapes = (around: number, capAround: number) => {
    const stalk = new THREE.LatheGeometry(
      [0, 0.15, 0.4, 0.7, 1].map((t) => new THREE.Vector2(radius * (1.6 - 0.75 * t + 0.25 * Math.sin(t * Math.PI)), height * t)),
      around,
    );
    const cap = new THREE.LatheGeometry(
      Array.from({ length: 6 }, (_, i) => {
        const a = (i / 5) * (Math.PI / 2);
        // Rim curls slightly down before the dome rises.
        return new THREE.Vector2(capRadius * Math.cos(a), capHeight * Math.sin(a) - (i === 0 ? capHeight * 0.18 : 0));
      }),
      capAround,
    );
    cap.translate(0, height - capHeight * 0.15, 0);
    const gills = new THREE.LatheGeometry([new THREE.Vector2(radius * 0.9, 0), new THREE.Vector2(capRadius * 0.98, -capHeight * 0.16)], capAround);
    gills.translate(0, height - capHeight * 0.15, 0);
    return [stalk, cap, gills];
  };
  const [stalk, cap, gills] = shapes(10, 16);
  const [farStalk, farCap, farGills] = shapes(5, 7);
  return [
    { geometry: stalk, material: stalkMat, matrix: new THREE.Matrix4(), farGeometry: farStalk },
    { geometry: cap, material: capMaterial, matrix: new THREE.Matrix4(), farGeometry: farCap },
    { geometry: gills, material: nodeMats.gills, matrix: new THREE.Matrix4(), farGeometry: farGills },
  ];
}

/** Parts for one node of each kind, in node-local space (scale 1). Instanced by World. */
export function nodeParts(kind: NodeKind): NodePart[] {
  switch (kind) {
    case 'shroom':
      return mushroom(3.5, 0.24, 1.4, 0.75, nodeMats.stalk, nodeMats.cap);
    case 'sporetree':
      return [
        ...mushroom(11, 0.75, 4.2, 1.8, nodeMats.treeStalk, nodeMats.treeCap),
        // A younger cap sprouting from the trunk.
        ...mushroom(2.4, 0.3, 2.1, 0.9, nodeMats.treeStalk, nodeMats.treeCap).map((p) => ({
          ...p,
          matrix: new THREE.Matrix4().makeRotationZ(-0.55).premultiply(new THREE.Matrix4().makeTranslation(0.5, 5.2, 0.3)).multiply(p.matrix),
        })),
      ];
    case 'rock':
      return [prop('moon_rock_03', 2.6, true)];
    case 'obsidian':
      return [{ ...prop('moon_rock_05', 2.3), material: nodeMats.obsidian }];
    case 'ferrite':
    case 'stannite':
    case 'argentite': {
      const c = kind === 'ferrite' ? P.signal : kind === 'stannite' ? P.mint : P.ice;
      return [
        prop('namaqualand_boulder_04', 2.4, true),
        part(new THREE.OctahedronGeometry(0.35, 0), nodeMats.vein(c), 0.55, 1.4, 0.45),
        part(new THREE.OctahedronGeometry(0.25, 0), nodeMats.vein(c), -0.6, 1.1, -0.35),
      ];
    }
    case 'salvage':
      return [
        part(new THREE.BoxGeometry(1.6, 0.7, 1.1), nodeMats.salvage, 0, 0.35, 0, 0, 0.3, 0.1),
        part(new THREE.CylinderGeometry(0.3, 0.3, 1.4, 6), nodeMats.salvage, 0.4, 0.9, 0.1, 0.5, 0, 1.2),
      ];
    case 'crystal':
      return [0, 1, 2, 3].map((i) => part(new THREE.ConeGeometry(0.3, 2.1 + i * 0.3, 5), nodeMats.crystal, (i % 2) * 0.5 - 0.25, 0.9, (i >> 1) * 0.5 - 0.25, (i - 1.5) * 0.25, i, (i % 2 ? 1 : -1) * 0.2));
    case 'flint':
      return [prop('moon_rock_01', 0.6, true)];
    case 'berry':
      return [part(new THREE.IcosahedronGeometry(0.6, 0), nodeMats.leaf, 0, 0.5), part(new THREE.IcosahedronGeometry(0.12, 0), nodeMats.berry, 0.35, 0.8, 0.2), part(new THREE.IcosahedronGeometry(0.12, 0), nodeMats.berry, -0.3, 0.7, -0.25)];
    case 'oxyfern':
      return [{ ...prop('fern_02', 1.6), material: fernMaterial() }];
    case 'sporepod':
      return [part(new THREE.CylinderGeometry(0.05, 0.08, 0.6, 5), nodeMats.stalk, 0, 0.3), part(new THREE.SphereGeometry(0.22, 7, 5), nodeMats.pod, 0, 0.65)];
    case 'moss':
      return [part(new THREE.SphereGeometry(0.5, 7, 4, 0, Math.PI * 2, 0, Math.PI / 2), nodeMats.moss)];
    case 'tuber':
      return [part(new THREE.ConeGeometry(0.25, 0.7, 5), nodeMats.leaf, 0, 0.35), part(new THREE.SphereGeometry(0.2, 6, 4), nodeMats.tuber, 0, 0.05)];
    case 'egg':
      return [part(new THREE.SphereGeometry(0.45, 9, 7), nodeMats.egg, 0, 0.55, 0, 0, 0, 0, 1)];
    case 'frostcap':
      return [...mushroom(0.55, 0.06, 0.32, 0.18, nodeMats.stalk, nodeMats.frostcap), ...mushroom(0.35, 0.04, 0.2, 0.12, nodeMats.stalk, nodeMats.frostcap).map((p) => ({
        ...p, matrix: new THREE.Matrix4().makeTranslation(0.3, 0, 0.15),
      }))];
    case 'bone':
      return [part(new THREE.CylinderGeometry(0.08, 0.1, 1, 5), nodeMats.bone, 0, 0.1, 0, 0, 0, Math.PI / 2), part(new THREE.SphereGeometry(0.14, 5, 4), nodeMats.bone, 0.5, 0.1)];
  }
}

// ---------- creatures ----------

/**
 * Each creature's body plan, size and skin, built by the creature kit. Families share a plan and differ in shape,
 * colour and glow; the Apex lifeforms and dungeon guardians are their kin grown huge.
 */
const CREATURE_SPECS: Record<Exclude<CreatureKind, 'blob'>, CreatureSpec> = {
  // Drift Plains
  skitter: { plan: 'crawler', size: 0.9, skin: 'chitin', color: 0x6a5a8c, accent: 0x2a2236, glow: 0xb06bff },
  drifter: { plan: 'grazer', size: 2.2, skin: 'hide', color: 0xc9c2e0, accent: 0x7c6f9a, reach: 1.3 },
  hopper: { plan: 'hopper', size: 0.55, skin: 'hide', color: 0xd8c08a, accent: 0x8a6a40 },
  dart_wasp: { plan: 'flyer', size: 0.9, skin: 'chitin', color: 0xc8d860, accent: 0x2a2a18 },
  nightfang: { plan: 'hunter', size: 1.2, skin: 'hide', color: 0x2c2838, accent: 0x15121c, glow: 0xb040ff, spines: 5 },
  mother: { plan: 'crawler', size: 4, skin: 'chitin', color: 0xb8704a, accent: 0x3a2014, glow: 0xff8a30, spines: 6, bulk: 1.2 },
  // Spore Forest
  sporeling: { plan: 'hopper', size: 0.9, skin: 'membrane', color: 0x8fd08a, accent: 0x3a6a30, glow: 0x9aff5a, spines: 3 },
  brute: { plan: 'hunter', size: 2.2, skin: 'chitin', color: 0x8a6a96, accent: 0x3a2a40, bulk: 1.7, spines: 4 },
  stalker: { plan: 'strider', size: 2.1, skin: 'scales', color: 0x5a6070, accent: 0x22262e, glow: 0xff4a6a },
  spore_wolf: { plan: 'hunter', size: 1.5, skin: 'hide', color: 0x7a6a9a, accent: 0x3a3048, glow: 0x9aff5a, spines: 6 },
  thornfang: { plan: 'strider', size: 2.8, skin: 'chitin', color: 0x9a4a80, accent: 0x3a1430, glow: 0xff5ad0, spines: 7 },
  elder: { plan: 'grazer', size: 9, skin: 'membrane', color: 0x8a5ab0, accent: 0x3a2050, glow: 0xd070ff, spines: 9, bulk: 1.3, reach: 1.5 },
  warden: { plan: 'walker', size: 4.2, skin: 'chitin', color: 0xa04a90, accent: 0x401a3a, glow: 0xff60e0, spines: 5, bulk: 1.5 },
  // Acid Marsh
  leech: { plan: 'serpent', size: 1.8, skin: 'membrane', color: 0x4a6a40, accent: 0x1a2a14, glow: 0xb0ff40 },
  husk: { plan: 'walker', size: 1.9, skin: 'hide', color: 0x5a6a48, accent: 0x262e1e, glow: 0xb0ff40 },
  bog_spitter: { plan: 'hopper', size: 1.4, skin: 'scales', color: 0x5a7a40, accent: 0x243018, glow: 0xc8ff40, spines: 4 },
  swamp_raptor: { plan: 'strider', size: 2.1, skin: 'scales', color: 0x3a6a5a, accent: 0x162a24, glow: 0x7affb0 },
  strider: { plan: 'grazer', size: 4.5, skin: 'hide', color: 0x7a8a6a, accent: 0x3a4430, reach: 1.6 },
  leviathan: { plan: 'hopper', size: 5.5, skin: 'membrane', color: 0x6a9a50, accent: 0x2a4020, glow: 0xc0ff50, spines: 8, bulk: 1.3 },
  sentinel: { plan: 'walker', size: 3.4, skin: 'chitin', color: 0x3a7a72, accent: 0x14302c, glow: 0xb0ff40, bulk: 1.4 },
  // Frost Peaks
  ice_stalker: { plan: 'hunter', size: 1.6, skin: 'hide', color: 0xd8e6f6, accent: 0x7a8aa0, glow: 0x7ad0ff, spines: 5 },
  golem: { plan: 'walker', size: 3.2, skin: 'chitin', color: 0x8a8e9a, accent: 0x40444e, glow: 0x7ad0ff, bulk: 2 },
  frost_wasp: { plan: 'flyer', size: 1.3, skin: 'chitin', color: 0xb8d8ff, accent: 0x40506a, glow: 0x7ad0ff },
  tusker: { plan: 'hunter', size: 2.5, skin: 'hide', color: 0xc8c8d8, accent: 0x5a5a6a, bulk: 2, spines: 3 },
  glacier_stego: { plan: 'grazer', size: 3.8, skin: 'scales', color: 0xb0c8e0, accent: 0x4a5a70, glow: 0x7ad0ff, spines: 9, bulk: 1.5 },
  wyrm: { plan: 'flyer', size: 7, skin: 'scales', color: 0xa8c0e8, accent: 0x3a4a6a, glow: 0x60c0ff, bulk: 1.5, serpentine: true, spines: 8 },
  matriarch: { plan: 'hunter', size: 3.2, skin: 'hide', color: 0xe0eaff, accent: 0x6a7aa0, glow: 0x60c0ff, spines: 8, bulk: 1.4 },
  // Shard Wastes
  shardback: { plan: 'crawler', size: 2.2, skin: 'chitin', color: 0xd09a6a, accent: 0x40281a, glow: 0xc070ff, spines: 7, bulk: 1.3, legPairs: 3 },
  scavenger: { plan: 'walker', size: 1.75, skin: 'hide', color: 0xc8805a, accent: 0x50301e },
  shard_wasp: { plan: 'flyer', size: 1.4, skin: 'chitin', color: 0xd090ff, accent: 0x40205a, glow: 0xd070ff },
  dune_runner: { plan: 'strider', size: 3, skin: 'hide', color: 0xe0b888, accent: 0x6a4a2a, bulk: 1.2 },
  dune_raptor: { plan: 'strider', size: 2.2, skin: 'scales', color: 0xd09060, accent: 0x5a3018, spines: 5 },
  void_rex: { plan: 'strider', size: 4.5, skin: 'chitin', color: 0x40384e, accent: 0x18141e, glow: 0xa050ff, spines: 8, bulk: 1.6 },
  queen: { plan: 'flyer', size: 5, skin: 'chitin', color: 0xc080e0, accent: 0x40205a, glow: 0xd070ff, bulk: 1.6 },
  tyrant: { plan: 'strider', size: 5.5, skin: 'chitin', color: 0x7a4a7a, accent: 0x2a142a, glow: 0xff4a6a, spines: 10, bulk: 1.8 },
  // Hunters' night
  lumen_hunter: { plan: 'hunter', size: 1.5, skin: 'membrane', color: 0x1e2a30, accent: 0x0c1418, glow: 0x40ffd8, spines: 6 },
};

/** A creature's scene object and its animator; the blob alone is a plain glowing sac. */
export function makeCreature(kind: CreatureKind): { obj: THREE.Group; animator: CreatureAnimator | null } {
  if (kind !== 'blob') return buildCreature(CREATURE_SPECS[kind]);
  // The blob stays a blob: a translucent, glowing sac around a bright core.
  const g = new THREE.Group();
  g.add(mesh(new THREE.SphereGeometry(0.9, 24, 16), new THREE.MeshPhysicalMaterial({
    color: P.acid, emissive: P.teal, emissiveIntensity: 0.4, roughness: 0.15, transmission: 0.6, thickness: 1.2, transparent: true, opacity: 0.85,
  }), 0, 0.9, 0));
  g.add(mesh(new THREE.SphereGeometry(0.3, 12, 8), glow(P.acid, 1.5), 0, 0.9, 0));
  return { obj: g, animator: null };
}

/** Glowing flora breathes: crystals, berries and pods pulse slowly, each at its own pace. */
export function pulseGlows(time: number): void {
  (nodeMats.crystal as THREE.MeshStandardMaterial).emissiveIntensity = 1.2 + 0.45 * Math.sin(time * 1.1);
  (nodeMats.berry as THREE.MeshStandardMaterial).emissiveIntensity = 1.0 + 0.35 * Math.sin(time * 1.7 + 1);
  (nodeMats.pod as THREE.MeshStandardMaterial).emissiveIntensity = 0.7 + 0.3 * Math.sin(time * 0.9 + 2);
}

/** Floating star badges over upgraded creatures. */
export function makeStars(n: number, height: number): THREE.Group {
  const g = new THREE.Group();
  const mat = glow(P.sun, 2);
  for (let i = 0; i < n; i++) g.add(mesh(new THREE.OctahedronGeometry(0.14, 0), mat, (i - (n - 1) / 2) * 0.35, height, 0));
  return g;
}

// ---------- projectiles ----------

export type ProjectileKind = 'bolt' | 'spore' | 'acid' | 'ice' | 'rock' | 'blood' | 'plasma';

export function makeProjectile(kind: ProjectileKind): THREE.Mesh {
  const looks: Record<ProjectileKind, [THREE.BufferGeometry, number]> = {
    bolt: [new THREE.CylinderGeometry(0.03, 0.03, 0.7, 4), P.cream],
    spore: [new THREE.SphereGeometry(0.22, 6, 5), P.acid],
    acid: [new THREE.SphereGeometry(0.3, 6, 5), P.acid],
    ice: [new THREE.OctahedronGeometry(0.3, 0), P.ice],
    rock: [new THREE.DodecahedronGeometry(0.4, 0), P.slate],
    blood: [new THREE.SphereGeometry(0.25, 6, 5), P.alarm],
    plasma: [new THREE.SphereGeometry(0.16, 8, 6), P.mint],
  };
  const [geo, color] = looks[kind];
  const m = new THREE.Mesh(geo, glow(color, kind === 'rock' ? 0.2 : kind === 'plasma' ? 3 : 1.5));
  if (kind === 'bolt') m.rotation.x = Math.PI / 2;
  return m;
}

// ---------- base pieces ----------

const pieceMats = {
  floor: std(P.slate, { ...FLOOR_PLATE }),
  wall: std(P.cream, { ...PANEL }),
  stripe: glow(P.signal, 0.8),
  dark: std(P.plum, { ...FLOOR_PLATE }),
  o2: glow(P.mint, 1.5),
  screen: glow(P.mint, 1.2),
  glass: toon({ color: P.ice, transparent: true, opacity: 0.35 }),
  timber: std(P.lavender, { ...STALK }),
  spike: std(P.bone, { ...ROCK }),
  fabric: std(P.peach, { ...HIDE }),
  fire: glow(P.signal, 2),
  lamp: glow(P.mint, 2),
  soil: std(P.plum),
  solar: std(0x10182a, { roughness: 0.15, metalness: 0.6 }),
  frame: std(0xc8ccd4, { roughness: 0.35, metalness: 0.8 }),
  portal: toon({ color: P.crystal, emissive: P.violet, emissiveIntensity: 1.5, transparent: true, opacity: 0.6, side: THREE.DoubleSide }),
  rust: std(P.rust, { ...RUST }),
  crystalGlass: new THREE.MeshPhysicalMaterial({ color: 0xd8c8ff, roughness: 0.05, metalness: 0, transmission: 0.85, thickness: 0.1, transparent: true, opacity: 0.55 }),
};

/** The child that animates or changes per state: door panel, the part lit while powered, plot crop, portal surface. */
export const PIECE_PART = { panel: 'panel', lit: 'lit', crop: 'crop', surface: 'surface', head: 'head', spin: 'spin', track: 'track' } as const;

/** How each building material looks: wall, floor and roof surfaces, framing, and an optional trim stripe. */
const MATERIAL_LOOK: Record<Exclude<Material, 'device'>, { wall: THREE.Material; floor: THREE.Material; roof: THREE.Material; frame: THREE.Material; trim: THREE.Material | null }> = {
  composite: { wall: pieceMats.wall, floor: pieceMats.floor, roof: pieceMats.wall, frame: pieceMats.dark, trim: pieceMats.stripe },
  timber: {
    // Warm honey boards between dark posts, so a timber hall reads as wood from across a clearing.
    wall: std(0xffe2bc, { ...PLANKS }), floor: std(0xf0d2ac, { ...PLANKS }), roof: std(0xd8bca4, { ...SHINGLES }),
    frame: std(0x8a6a58, { ...PLANKS }), trim: null,
  },
  ironite: {
    wall: std(0x9aa2ae, { ...STEEL }), floor: std(0x8a929e, { ...STEEL }), roof: std(0x8a929e, { ...STEEL }),
    frame: std(0x5a5048, { ...RUST }), trim: pieceMats.rust,
  },
  glass: {
    wall: pieceMats.crystalGlass, floor: pieceMats.crystalGlass, roof: pieceMats.crystalGlass,
    frame: std(0xcfd8e8, { roughness: 0.3, metalness: 0.8 }), trim: null,
  },
};

/** How far a roof panel runs past the wall under its low edge (metres). */
const ROOF_EAVE = 0.35;

/** A structural piece: geometry from its shape, surfaces from its material. */
function makeStructure(kind: PieceKind): THREE.Group {
  const g = new THREE.Group();
  const W = WALL_HEIGHT;
  const def = PIECE_DEFS[kind];
  if (def.material === 'device') throw new Error(`${kind} is not structural`);
  const look = MATERIAL_LOOK[def.material];
  const trim = (y: number, h = 0.12) => {
    if (look.trim) g.add(mesh(new THREE.BoxGeometry(GRID, h, 0.32), look.trim, 0, y, 0));
  };
  switch (def.shape) {
    case 'floor':
      g.add(mesh(new THREE.BoxGeometry(GRID, 0.2, GRID), look.floor, 0, 0.1, 0));
      break;
    case 'wall':
      g.add(mesh(new THREE.BoxGeometry(GRID, W, 0.3), look.wall, 0, W / 2, 0));
      trim(2.1);
      break;
    case 'half_wall':
      g.add(mesh(new THREE.BoxGeometry(GRID, 1.3, 0.3), look.wall, 0, 0.65, 0));
      trim(1.25, 0.08);
      break;
    case 'window':
      if (def.material === 'glass') {
        // A full pane in a thin frame.
        g.add(mesh(new THREE.BoxGeometry(GRID - 0.1, W - 0.1, 0.06), look.wall, 0, W / 2, 0));
        for (const x of [-GRID / 2 + 0.05, GRID / 2 - 0.05]) g.add(mesh(new THREE.BoxGeometry(0.1, W, 0.14), look.frame, x, W / 2, 0));
        g.add(mesh(new THREE.BoxGeometry(GRID, 0.1, 0.14), look.frame, 0, W - 0.05, 0), mesh(new THREE.BoxGeometry(GRID, 0.1, 0.14), look.frame, 0, 0.05, 0));
        break;
      }
      g.add(mesh(new THREE.BoxGeometry(GRID, 1.0, 0.3), look.wall, 0, 0.5, 0));
      g.add(mesh(new THREE.BoxGeometry(GRID, 0.6, 0.3), look.wall, 0, W - 0.3, 0));
      g.add(mesh(new THREE.BoxGeometry(0.3, 1.0, 0.3), look.wall, -0.85, 1.5, 0), mesh(new THREE.BoxGeometry(0.3, 1.0, 0.3), look.wall, 0.85, 1.5, 0));
      g.add(mesh(new THREE.BoxGeometry(1.4, 1.0, 0.05), pieceMats.glass, 0, 1.5, 0));
      break;
    case 'door': {
      g.add(mesh(new THREE.BoxGeometry(0.2, W, 0.34), look.frame, -GRID / 2 + 0.1, W / 2, 0));
      g.add(mesh(new THREE.BoxGeometry(0.2, W, 0.34), look.frame, GRID / 2 - 0.1, W / 2, 0));
      g.add(mesh(new THREE.BoxGeometry(GRID, 0.3, 0.34), look.frame, 0, W - 0.15, 0));
      // Hinged on the left post; Base rotates this group to open the door.
      const panel = new THREE.Group();
      panel.name = PIECE_PART.panel;
      panel.position.set(-GRID / 2 + 0.2, 0, 0);
      panel.add(mesh(new THREE.BoxGeometry(GRID - 0.4, W - 0.3, 0.12), look.wall, (GRID - 0.4) / 2, (W - 0.3) / 2, 0));
      if (look.trim) panel.add(mesh(new THREE.BoxGeometry(0.5, 0.1, 0.14), look.trim, (GRID - 0.4) / 2, 1.3, 0));
      if (def.material === 'ironite') for (let i = 0; i < 3; i++) panel.add(mesh(new THREE.BoxGeometry(0.08, W - 0.4, 0.16), look.frame, 0.3 + i * 0.5, (W - 0.3) / 2, 0));
      if (kind === 'airlock') {
        // A pressure seal: a glowing gasket round the frame and a porthole in the hatch.
        g.add(mesh(new THREE.BoxGeometry(GRID - 0.3, 0.06, 0.4), pieceMats.o2, 0, W - 0.33, 0));
        for (const x of [-GRID / 2 + 0.23, GRID / 2 - 0.23]) g.add(mesh(new THREE.BoxGeometry(0.06, W - 0.4, 0.4), pieceMats.o2, x, (W - 0.4) / 2, 0));
        const port = mesh(new THREE.CylinderGeometry(0.22, 0.22, 0.14, 16), pieceMats.glass, (GRID - 0.4) / 2, 1.7, 0);
        port.rotation.x = Math.PI / 2;
        panel.add(port);
      }
      g.add(panel);
      break;
    }
    case 'ramp':
    case 'roof':
    case 'roof_steep': {
      const rise = slopeRise(kind);
      const length = Math.hypot(GRID, rise);
      const isRamp = def.shape === 'ramp';
      const tilt = -Math.atan2(rise, GRID);
      // Roofs run past the wall below as an eave, so a roof reads as a roof and not a lid.
      const eave = isRamp ? 0 : ROOF_EAVE;
      const slab = mesh(new THREE.BoxGeometry(GRID, isRamp ? 0.2 : 0.16, length + eave), isRamp ? look.floor : look.roof, 0, rise / 2, 0);
      // Climbs toward +z: tilt the +z end up. The eave hangs off the low (-z) end.
      slab.rotation.x = tilt;
      slab.position.add(new THREE.Vector3(0, Math.sin(-tilt) * -eave / 2, Math.cos(tilt) * -eave / 2));
      g.add(slab);
      if (!isRamp) {
        // A fascia board along the eave's edge.
        const fascia = mesh(new THREE.BoxGeometry(GRID + 0.04, 0.22, 0.06), look.frame, 0, Math.sin(-tilt) * -(length / 2 + eave) + rise / 2 - 0.04, -Math.cos(tilt) * (length / 2 + eave));
        fascia.rotation.x = tilt;
        g.add(fascia);
      }
      if (isRamp) {
        const step = look.trim ?? look.frame;
        for (let i = 0; i < 5; i++) g.add(mesh(new THREE.BoxGeometry(GRID, 0.06, 0.08), step, 0, 0.2 + (i + 0.5) * (W / 5), -GRID / 2 + (i + 0.5) * (GRID / 5)));
      }
      break;
    }
    case 'gable': {
      // A right triangle filling a roof end over one cell: low at local -x, up to the roof's rise at +x.
      const rise = pieceHeight(kind);
      const tri = new THREE.Shape([new THREE.Vector2(-GRID / 2, 0), new THREE.Vector2(GRID / 2, 0), new THREE.Vector2(GRID / 2, rise)]);
      const panel = new THREE.ExtrudeGeometry(tri, { depth: 0.2, bevelEnabled: false });
      panel.translate(0, 0, -0.1);
      g.add(mesh(panel, look.wall));
      // A frame board along the slope, where the roof meets it.
      const edge = mesh(new THREE.BoxGeometry(Math.hypot(GRID, rise), 0.08, 0.24), look.frame, 0, rise / 2, 0);
      edge.rotation.z = Math.atan2(rise, GRID);
      g.add(edge);
      break;
    }
    case 'beam':
      g.add(mesh(new THREE.BoxGeometry(GRID, BEAM_THICKNESS, BEAM_THICKNESS), look.frame, 0, W - BEAM_THICKNESS / 2, 0));
      break;
    case 'pillar':
      if (def.material === 'timber') g.add(mesh(new THREE.CylinderGeometry(0.2, 0.22, W, 8), look.frame, 0, W / 2, 0));
      else g.add(mesh(new THREE.BoxGeometry(0.4, W, 0.4), look.wall, 0, W / 2, 0), mesh(new THREE.BoxGeometry(0.5, 0.15, 0.5), look.frame, 0, W - 0.08, 0));
      break;
    case 'spikes':
      g.add(mesh(new THREE.BoxGeometry(GRID, 0.4, 0.4), look.frame, 0, 0.2, 0));
      for (let i = 0; i < 5; i++) {
        const s = def.material === 'timber'
          ? mesh(new THREE.ConeGeometry(0.16, 2.2, 6), pieceMats.timber, -0.8 + i * 0.4, 1.3, 0)
          : mesh(new THREE.ConeGeometry(0.12, 1.8, 4), pieceMats.spike, -0.8 + i * 0.4, 1.1, 0);
        s.rotation.x = (i % 2 ? 1 : -1) * 0.5;
        g.add(s);
      }
      break;
    case 'object':
      throw new Error(`${kind} is not structural`);
  }
  return g;
}

/** Where smoke leaves each fired station, in the piece's own space: chimney tops, or the stove's hotplate. */
export const SMOKE_FROM: Partial<Record<PieceKind, [number, number, number]>> = {
  smelter: [0.3, 2.75, 0], kiln: [0, 1.35, 0], blast_furnace: [0, 3.95, 0], stove: [0, 0.9, 0],
};

export function makePiece(kind: PieceKind): THREE.Group {
  if (shapeOf(kind) !== 'object') return makeStructure(kind);
  const g = new THREE.Group();
  const wood = MATERIAL_LOOK.timber.wall;
  switch (kind) {
    case 'void_anvil':
      g.add(mesh(new THREE.BoxGeometry(0.5, 0.6, 0.5), MATERIAL_LOOK.ironite.frame, 0, 0.3, 0));
      g.add(mesh(new THREE.BoxGeometry(1.1, 0.3, 0.45), MATERIAL_LOOK.ironite.wall, 0, 0.75, 0));
      g.add(mesh(new THREE.OctahedronGeometry(0.15, 0), glow(P.crystal, 1.2), 0.4, 1.0, 0));
      break;
    case 'crystal_lens':
      g.add(mesh(new THREE.CylinderGeometry(0.08, 0.12, 1.4, 8), MATERIAL_LOOK.glass.frame, 0, 0.7, 0));
      g.add(mesh(new THREE.TorusGeometry(0.4, 0.05, 8, 24), MATERIAL_LOOK.glass.frame, 0, 1.6, 0));
      g.add(mesh(new THREE.CircleGeometry(0.38, 24), pieceMats.crystalGlass, 0, 1.6, 0));
      break;
    case 'turret': {
      g.add(mesh(new THREE.CylinderGeometry(0.5, 0.65, 1.0, 10), MATERIAL_LOOK.ironite.frame, 0, 0.5, 0));
      // The head swivels to track targets (see Game.stepTurrets).
      const head = new THREE.Group();
      head.name = PIECE_PART.head;
      head.position.y = 1.3;
      head.add(mesh(new THREE.BoxGeometry(0.6, 0.45, 0.7), MATERIAL_LOOK.ironite.wall, 0, 0, 0));
      head.add(mesh(new THREE.CylinderGeometry(0.06, 0.06, 0.9, 8), pieceMats.dark, 0, 0.05, 0.6));
      head.children[1].rotation.x = Math.PI / 2;
      head.add(mesh(new THREE.BoxGeometry(0.1, 0.06, 0.06), glow(P.alarm, 1.5), 0, 0.18, 0.36));
      g.add(head);
      break;
    }
    case 'chair':
      g.add(mesh(new THREE.BoxGeometry(0.55, 0.08, 0.55), wood, 0, 0.5, 0));
      g.add(mesh(new THREE.BoxGeometry(0.55, 0.6, 0.06), wood, 0, 0.82, -0.25));
      for (const [x, z] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) g.add(mesh(new THREE.BoxGeometry(0.06, 0.5, 0.06), pieceMats.timber, x * 0.23, 0.25, z * 0.23));
      break;
    case 'rug': {
      const rug = mesh(new THREE.PlaneGeometry(2.0, 1.4), pieceMats.fabric, 0, 0.03, 0);
      rug.rotation.x = -Math.PI / 2;
      g.add(rug);
      break;
    }
    case 'shelf':
      for (const y of [0.4, 0.9, 1.4]) g.add(mesh(new THREE.BoxGeometry(1.4, 0.06, 0.4), wood, 0, y, 0));
      for (const x of [-0.68, 0.68]) g.add(mesh(new THREE.BoxGeometry(0.06, 1.6, 0.4), wood, x, 0.8, 0));
      break;
    case 'trophy_stand':
      g.add(mesh(new THREE.CylinderGeometry(0.25, 0.3, 0.9, 8), wood, 0, 0.45, 0));
      g.add(mesh(new THREE.DodecahedronGeometry(0.28, 0), pieceMats.spike, 0, 1.15, 0));
      break;
    case 'armor_stand':
      g.add(mesh(new THREE.CylinderGeometry(0.05, 0.05, 1.7, 6), pieceMats.timber, 0, 0.85, 0));
      g.add(mesh(new THREE.BoxGeometry(0.7, 0.06, 0.06), pieceMats.timber, 0, 1.45, 0));
      g.add(mesh(new THREE.BoxGeometry(0.5, 0.6, 0.25), MATERIAL_LOOK.ironite.wall, 0, 1.15, 0));
      g.add(mesh(new THREE.CylinderGeometry(0.35, 0.35, 0.06, 10), pieceMats.timber, 0, 0.03, 0));
      break;
    case 'solar_panel': {
      g.add(mesh(new THREE.CylinderGeometry(0.06, 0.08, 1.0, 6), pieceMats.dark, 0, 0.5, 0));
      // A dark cell array tilted toward the sun's path, in a light frame.
      const array = new THREE.Group();
      array.name = PIECE_PART.track;
      array.position.y = 1.05;
      array.rotation.order = 'YXZ';
      array.rotation.x = -0.5;
      array.add(mesh(new THREE.BoxGeometry(1.7, 0.05, 1.2), pieceMats.solar, 0, 0, 0));
      array.add(mesh(new THREE.BoxGeometry(1.76, 0.04, 0.05), pieceMats.frame, 0, 0, 0.62), mesh(new THREE.BoxGeometry(1.76, 0.04, 0.05), pieceMats.frame, 0, 0, -0.62));
      for (const x of [-0.43, 0, 0.43]) array.add(mesh(new THREE.BoxGeometry(0.02, 0.055, 1.2), pieceMats.frame, x, 0, 0));
      g.add(array);
      break;
    }
    case 'biomass_burner': {
      g.add(mesh(new THREE.CylinderGeometry(0.5, 0.6, 1.0, 10), MATERIAL_LOOK.ironite.frame, 0, 0.5, 0));
      g.add(mesh(new THREE.CylinderGeometry(0.12, 0.12, 1.2, 8), pieceMats.dark, 0.25, 1.5, 0));
      const fire = mesh(new THREE.BoxGeometry(0.4, 0.25, 0.08), pieceMats.fire, 0, 0.45, 0.56);
      fire.name = PIECE_PART.lit;
      fire.castShadow = false;
      g.add(fire);
      break;
    }
    case 'battery': {
      g.add(mesh(new THREE.BoxGeometry(1.0, 0.8, 0.6), pieceMats.dark, 0, 0.4, 0));
      g.add(mesh(new THREE.BoxGeometry(1.02, 0.06, 0.62), pieceMats.stripe, 0, 0.7, 0));
      // The charge gauge: Base scales it with the stored energy.
      const gauge = mesh(new THREE.BoxGeometry(0.7, 0.12, 0.02), pieceMats.screen, 0, 0.4, 0.31);
      gauge.name = PIECE_PART.lit;
      g.add(gauge);
      break;
    }
    case 'pylon': {
      g.add(mesh(new THREE.CylinderGeometry(0.06, 0.12, 4, 6), pieceMats.frame, 0, 2, 0));
      g.add(mesh(new THREE.BoxGeometry(0.9, 0.06, 0.06), pieceMats.frame, 0, 3.6, 0));
      const beacon = mesh(new THREE.SphereGeometry(0.1, 8, 6), pieceMats.o2, 0, 4.05, 0);
      beacon.name = PIECE_PART.lit;
      g.add(beacon);
      break;
    }
    case 'banner_forest':
    case 'banner_frost':
      g.add(mesh(new THREE.CylinderGeometry(0.04, 0.04, 2.4, 5), pieceMats.dark, 0, 1.2, 0));
      g.add(mesh(new THREE.BoxGeometry(0.7, 1.2, 0.03), std(kind === 'banner_forest' ? 0x8a3f78 : 0xd8e6f2, { ...HIDE }), 0.38, 1.7, 0));
      break;
    case 'generator':
      g.add(sceneModel('lander', 2.2));
      g.add(mesh(new THREE.TorusGeometry(0.75, 0.05, 6, 24), pieceMats.o2, 0, 1.0, 0));
      g.children[1].rotation.x = Math.PI / 2;
      // The ring turns slowly while it pumps air.
      g.children[1].name = PIECE_PART.spin;
      break;
    case 'fabricator':
      g.add(mesh(new THREE.BoxGeometry(1.2, 1, 1.2), pieceMats.dark, 0, 0.5, 0));
      g.add(mesh(new THREE.BoxGeometry(0.9, 0.5, 0.05), pieceMats.screen, 0, 1.1, 0.4));
      g.add(mesh(new THREE.CylinderGeometry(0.06, 0.06, 0.8, 5), pieceMats.stripe, 0.5, 1.4, -0.4));
      break;
    case 'drill': {
      // A derrick over the deposit: four legs, a motor housing, and the bit going into the ground.
      for (const [x, z] of [[-0.6, -0.6], [0.6, -0.6], [-0.6, 0.6], [0.6, 0.6]]) {
        const leg = mesh(new THREE.BoxGeometry(0.12, 2.6, 0.12), pieceMats.frame, x * 0.8, 1.2, z * 0.8);
        leg.rotation.set(-z * 0.15, 0, x * 0.15);
        g.add(leg);
      }
      g.add(mesh(new THREE.BoxGeometry(0.8, 0.6, 0.8), MATERIAL_LOOK.ironite.wall, 0, 2.4, 0));
      // The bit turns while the drill works (Base.animate); a flute stripe makes the spin visible.
      const bit = new THREE.Group();
      bit.name = PIECE_PART.spin;
      bit.add(mesh(new THREE.CylinderGeometry(0.12, 0.03, 2.2, 8), pieceMats.dark, 0, 1.1, 0));
      bit.add(mesh(new THREE.BoxGeometry(0.03, 1.8, 0.2), pieceMats.stripe, 0.05, 1.2, 0));
      g.add(bit);
      g.add(mesh(new THREE.BoxGeometry(0.9, 0.5, 0.5), pieceMats.dark, 0.9, 0.25, 0));
      const lamp = mesh(new THREE.BoxGeometry(0.2, 0.08, 0.05), pieceMats.stripe, 0, 2.4, 0.42);
      lamp.name = PIECE_PART.lit;
      g.add(lamp);
      break;
    }
    case 'hauler': {
      // A landing pad with a charging mast; the drone itself lives in Haulers while it flies.
      g.add(mesh(new THREE.CylinderGeometry(0.9, 1.0, 0.15, 16), pieceMats.dark, 0, 0.08, 0));
      g.add(mesh(new THREE.TorusGeometry(0.75, 0.04, 6, 24), pieceMats.o2, 0, 0.17, 0));
      g.children[g.children.length - 1].rotation.x = Math.PI / 2;
      g.add(mesh(new THREE.CylinderGeometry(0.05, 0.05, 1.4, 6), pieceMats.frame, 0.85, 0.7, 0));
      const light = mesh(new THREE.SphereGeometry(0.08, 8, 6), pieceMats.lamp, 0.85, 1.45, 0);
      light.name = PIECE_PART.lit;
      g.add(light);
      break;
    }
    case 'lab': {
      // A bench with a sample chamber and a holo-screen; the screen lights while powered.
      g.add(mesh(new THREE.BoxGeometry(1.4, 0.9, 0.8), pieceMats.dark, 0, 0.45, 0));
      g.add(mesh(new THREE.CylinderGeometry(0.22, 0.22, 0.5, 12), pieceMats.glass, -0.4, 1.15, 0));
      g.add(mesh(new THREE.CylinderGeometry(0.24, 0.24, 0.06, 12), pieceMats.frame, -0.4, 0.92, 0));
      const screen = mesh(new THREE.BoxGeometry(0.7, 0.45, 0.03), pieceMats.screen, 0.3, 1.35, -0.2);
      screen.name = PIECE_PART.lit;
      screen.rotation.x = -0.25;
      g.add(screen);
      break;
    }
    case 'tool_rack':
      g.add(mesh(new THREE.BoxGeometry(1.2, 1.4, 0.15), pieceMats.timber, 0, 0.7, 0));
      for (let i = 0; i < 3; i++) g.add(mesh(new THREE.BoxGeometry(0.08, 0.8, 0.08), pieceMats.dark, -0.4 + i * 0.4, 0.9, 0.12));
      break;
    case 'power_coupler':
      g.add(mesh(new THREE.CylinderGeometry(0.45, 0.55, 1.2, 8), pieceMats.dark, 0, 0.6, 0));
      g.add(mesh(new THREE.TorusGeometry(0.5, 0.06, 5, 12), pieceMats.screen, 0, 1.0, 0));
      break;
    case 'precision_lathe':
      g.add(mesh(new THREE.BoxGeometry(1.2, 0.9, 0.7), pieceMats.dark, 0, 0.45, 0));
      g.add(mesh(new THREE.CylinderGeometry(0.15, 0.15, 0.9, 8), pieceMats.stripe, 0, 1.05, 0));
      break;
    case 'smelter':
      g.add(mesh(new THREE.CylinderGeometry(0.6, 0.75, 1.8, 8), pieceMats.dark, 0, 0.9, 0));
      g.add(mesh(new THREE.BoxGeometry(0.4, 0.3, 0.1), pieceMats.fire, 0, 0.4, 0.68));
      g.add(mesh(new THREE.CylinderGeometry(0.15, 0.15, 1, 6), pieceMats.dark, 0.3, 2.2, 0));
      break;
    case 'kiln':
      // A squat clay dome with a glowing mouth.
      g.add(mesh(new THREE.SphereGeometry(0.85, 14, 10, 0, Math.PI * 2, 0, Math.PI / 2), pieceMats.spike, 0, 0, 0));
      g.add(mesh(new THREE.BoxGeometry(0.4, 0.3, 0.1), pieceMats.fire, 0, 0.2, 0.78));
      g.add(mesh(new THREE.CylinderGeometry(0.12, 0.12, 0.6, 8), pieceMats.dark, 0, 1.0, 0));
      break;
    case 'blast_furnace':
      g.add(mesh(new THREE.CylinderGeometry(0.7, 1.0, 2.6, 10), pieceMats.rust, 0, 1.3, 0));
      g.add(mesh(new THREE.BoxGeometry(0.5, 0.4, 0.1), pieceMats.fire, 0, 0.5, 0.95));
      g.add(mesh(new THREE.TorusGeometry(0.85, 0.08, 6, 16), pieceMats.dark, 0, 1.8, 0));
      g.children[2].rotation.x = Math.PI / 2;
      g.add(mesh(new THREE.CylinderGeometry(0.2, 0.2, 1.4, 8), pieceMats.dark, 0, 3.2, 0));
      break;
    case 'cooking_pot':
      g.add(mesh(new THREE.SphereGeometry(0.45, 14, 10, 0, Math.PI * 2, Math.PI / 2, Math.PI / 2), pieceMats.dark, 0, 0.75, 0));
      for (const a of [0, 2.1, 4.2]) {
        const leg = mesh(new THREE.CylinderGeometry(0.04, 0.04, 0.9, 6), pieceMats.dark, Math.cos(a) * 0.4, 0.45, Math.sin(a) * 0.4);
        leg.rotation.set(Math.sin(a) * 0.3, 0, -Math.cos(a) * 0.3);
        g.add(leg);
      }
      g.add(mesh(new THREE.CylinderGeometry(0.42, 0.42, 0.04, 14), pieceMats.fire, 0, 0.74, 0));
      break;
    case 'stove':
      g.add(mesh(new THREE.BoxGeometry(1.1, 0.8, 0.8), pieceMats.dark, 0, 0.4, 0));
      g.add(mesh(new THREE.BoxGeometry(0.9, 0.05, 0.6), pieceMats.fire, 0, 0.83, 0));
      break;
    case 'forge':
      g.add(mesh(new THREE.BoxGeometry(1.3, 1.0, 1.0), pieceMats.dark, 0, 0.5, 0));
      g.add(mesh(new THREE.OctahedronGeometry(0.4, 0), nodeMats.crystal, 0, 1.4, 0));
      break;
    case 'chest':
      g.add(mesh(new THREE.BoxGeometry(1.1, 0.7, 0.7), pieceMats.dark, 0, 0.35, 0));
      g.add(mesh(new THREE.BoxGeometry(1.12, 0.06, 0.72), pieceMats.stripe, 0, 0.6, 0));
      break;
    case 'bed':
      g.add(mesh(new THREE.BoxGeometry(1.1, 0.4, 1.9), pieceMats.dark, 0, 0.2, 0));
      g.add(mesh(new THREE.BoxGeometry(1.0, 0.15, 1.8), pieceMats.fabric, 0, 0.47, 0));
      g.add(mesh(new THREE.BoxGeometry(0.6, 0.12, 0.35), pieceMats.fabric, 0, 0.6, -0.6));
      break;
    case 'heater': {
      // A radiator cabinet with glowing coils behind a grille.
      g.add(mesh(new THREE.BoxGeometry(0.9, 1.1, 0.4), pieceMats.dark, 0, 0.55, 0));
      const coils = new THREE.Group();
      coils.name = PIECE_PART.lit;
      for (let i = 0; i < 4; i++) coils.add(mesh(new THREE.BoxGeometry(0.7, 0.05, 0.04), pieceMats.fire, 0, 0.3 + i * 0.18, 0.2));
      g.add(coils);
      break;
    }
    case 'reclaimer': {
      // A squat pump on a ring of vents that breathes calm air into the ground; the vents glow while it works.
      g.add(mesh(new THREE.CylinderGeometry(0.9, 1.1, 0.5, 12), pieceMats.dark, 0, 0.25, 0));
      g.add(mesh(new THREE.CylinderGeometry(0.35, 0.45, 1.6, 10), MATERIAL_LOOK.ironite.wall, 0, 1.2, 0));
      g.add(mesh(new THREE.SphereGeometry(0.4, 12, 8, 0, Math.PI * 2, 0, Math.PI / 2), pieceMats.glass, 0, 2.0, 0));
      const vents = new THREE.Group();
      vents.name = PIECE_PART.lit;
      for (let i = 0; i < 6; i++) {
        const a = (i / 6) * Math.PI * 2;
        vents.add(mesh(new THREE.BoxGeometry(0.22, 0.08, 0.22), pieceMats.o2, Math.cos(a) * 0.75, 0.52, Math.sin(a) * 0.75));
      }
      g.add(vents);
      break;
    }
    case 'lamp': {
      g.add(mesh(new THREE.CylinderGeometry(0.05, 0.08, 1.8, 5), pieceMats.dark, 0, 0.9, 0));
      const bulb = mesh(new THREE.SphereGeometry(0.22, 8, 6), pieceMats.lamp, 0, 1.9, 0);
      bulb.name = PIECE_PART.lit;
      g.add(bulb);
      g.add(mesh(new THREE.SphereGeometry(0.24, 8, 6), pieceMats.glass, 0, 1.9, 0));
      break;
    }
    case 'table':
      g.add(mesh(new THREE.BoxGeometry(1.2, 0.08, 0.8), pieceMats.floor, 0, 0.8, 0));
      for (const [x, z] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) g.add(mesh(new THREE.BoxGeometry(0.08, 0.8, 0.08), pieceMats.dark, x * 0.5, 0.4, z * 0.3));
      break;
    case 'banner':
      g.add(mesh(new THREE.CylinderGeometry(0.04, 0.04, 2.4, 5), pieceMats.dark, 0, 1.2, 0));
      g.add(mesh(new THREE.BoxGeometry(0.7, 1.2, 0.03), pieceMats.fabric, 0.38, 1.7, 0));
      break;
    case 'portal': {
      g.add(mesh(new THREE.TorusGeometry(1.1, 0.15, 6, 16), pieceMats.timber, 0, 1.4, 0));
      const surface = mesh(new THREE.CircleGeometry(1.0, 16), pieceMats.portal, 0, 1.4, 0);
      surface.name = PIECE_PART.surface;
      surface.castShadow = false;
      g.add(surface);
      break;
    }
    case 'grow_plot': {
      g.add(mesh(new THREE.BoxGeometry(1.8, 0.25, 1.8), pieceMats.soil, 0, 0.12, 0));
      const crop = new THREE.Group();
      crop.name = PIECE_PART.crop;
      for (let i = 0; i < 4; i++) crop.add(mesh(new THREE.ConeGeometry(0.15, 0.6, 4), nodeMats.leaf, ((i % 2) - 0.5) * 0.9, 0.5, ((i >> 1) - 0.5) * 0.9));
      crop.visible = false;
      g.add(crop);
      break;
    }
    case 'sled': {
      // The rover: a low chassis on four fat wheels, an open seat behind a glass-domed cab, a cargo rack, and
      // headlights (the `lit` part) that come on when driven at night.
      g.add(mesh(new THREE.BoxGeometry(1.6, 0.35, 2.6), pieceMats.dark, 0, 0.55, 0));
      g.add(mesh(new THREE.BoxGeometry(1.4, 0.5, 0.9), MATERIAL_LOOK.ironite.wall, 0, 0.95, 0.6));
      g.add(mesh(new THREE.SphereGeometry(0.55, 12, 8, 0, Math.PI * 2, 0, Math.PI / 2), pieceMats.glass, 0, 1.2, 0.6));
      g.add(mesh(new THREE.BoxGeometry(1.5, 0.25, 0.9), pieceMats.frame, 0, 0.85, -0.85));
      for (const [x, z] of [[-0.85, 0.85], [0.85, 0.85], [-0.85, -0.85], [0.85, -0.85]]) {
        const wheel = mesh(new THREE.CylinderGeometry(0.38, 0.38, 0.3, 14), pieceMats.dark, x, 0.38, z);
        wheel.rotation.z = Math.PI / 2;
        g.add(wheel);
      }
      g.add(mesh(new THREE.BoxGeometry(1.62, 0.06, 2.62), pieceMats.stripe, 0, 0.74, 0));
      const lights = new THREE.Group();
      lights.name = PIECE_PART.lit;
      for (const x of [-0.5, 0.5]) lights.add(mesh(new THREE.BoxGeometry(0.25, 0.12, 0.05), pieceMats.lamp, x, 0.8, 1.31));
      const beam = new THREE.SpotLight(0xfff2dc, 40, 30, 0.5, 0.5, 1.2);
      beam.position.set(0, 0.9, 1.3);
      beam.target.position.set(0, 0, 12);
      lights.add(beam, beam.target);
      lights.visible = false;
      g.add(lights);
      break;
    }
  }
  return g;
}

// ---------- world features ----------

export function makeCrashPod(): THREE.Group {
  const g = new THREE.Group();
  // The escape pod came in hard: tilted and half a metre into the dirt.
  const pod = sceneModel('escape_pod', 4.6);
  pod.rotation.set(0.32, 0.6, 0.18);
  pod.position.y = -0.5;
  g.add(pod);
  // A burn on the ground, not a hole in it: translucent, so the ground's own texture shows through.
  const scorch = mesh(new THREE.CircleGeometry(4.5, 24), new THREE.MeshBasicMaterial({ color: P.ink, transparent: true, opacity: 0.45, depthWrite: false }), 0, 0.03, 0);
  scorch.receiveShadow = false;
  scorch.rotation.x = -Math.PI / 2;
  g.add(scorch);
  g.add(mesh(new THREE.BoxGeometry(1.2, 1, 1.2), pieceMats.dark, 2.8, 0.5, 1.5));
  g.add(mesh(new THREE.BoxGeometry(0.9, 0.5, 0.05), pieceMats.screen, 2.8, 1.1, 2.1));
  g.add(mesh(new THREE.CylinderGeometry(0.35, 0.35, 1.4, 8), pieceMats.o2, -2.6, 0.9, 1.4));
  return g;
}

export function makeBeam(color: number, height = 220): THREE.Mesh {
  const beam = new THREE.Mesh(
    new THREE.CylinderGeometry(0.6, 0.6, height, 8, 1, true),
    new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.35, depthWrite: false }),
  );
  beam.position.y = height / 2;
  return beam;
}

/** An Apex den: a ring of bone ribs around a plinth at the heart of its territory, with its sky beacon. */
export function makeAltar(color: number): { root: THREE.Group; beam: THREE.Mesh } {
  const g = new THREE.Group();
  const bone = std(P.bone, { ...ROCK });
  for (let i = 0; i < 10; i++) {
    const a = (i / 10) * Math.PI * 2;
    const rib = mesh(new THREE.ConeGeometry(0.35, 4 + (i % 3), 5), bone, Math.cos(a) * 7, 1.5, Math.sin(a) * 7);
    rib.rotation.set(Math.sin(a) * -0.5, 0, Math.cos(a) * 0.5);
    g.add(rib);
  }
  g.add(mesh(new THREE.CylinderGeometry(1, 1.3, 1.2, 7), std(P.plum, { ...ROCK }), 0, 0.6, 0));
  g.add(mesh(new THREE.OctahedronGeometry(0.35, 0), glow(color, 2), 0, 1.6, 0));
  const beam = makeBeam(color);
  g.add(beam);
  return { root: g, beam };
}

/** Data spire: a tall alien obelisk that reveals a lair when read. */
export function makeSpire(): THREE.Group {
  const g = new THREE.Group();
  g.add(mesh(new THREE.CylinderGeometry(0.3, 0.9, 7, 5), std(P.plum, { ...ROCK }), 0, 3.5, 0));
  // The crystal turns and the rings breathe (World.update).
  const crystal = mesh(new THREE.OctahedronGeometry(0.5, 0), glow(P.mint, 2), 0, 7.6, 0);
  crystal.name = PIECE_PART.spin;
  g.add(crystal);
  for (let i = 0; i < 3; i++) g.add(mesh(new THREE.TorusGeometry(0.7 - i * 0.12, 0.04, 4, 12), glow(P.mint, 1), 0, 2 + i * 1.6, 0));
  return g;
}

/** Spore nest: a pulsing mound that spawns sporelings until destroyed. */
export function makeNest(): THREE.Group {
  const g = new THREE.Group();
  g.add(mesh(new THREE.SphereGeometry(1.6, 9, 6, 0, Math.PI * 2, 0, Math.PI / 2), std(P.violet, { ...HIDE }), 0, 0, 0));
  for (let i = 0; i < 5; i++) g.add(mesh(new THREE.SphereGeometry(0.3, 6, 5), glow(P.acid, 1.2), Math.cos(i * 1.3) * 1.1, 0.8 + (i % 2) * 0.4, Math.sin(i * 1.3) * 1.1));
  return g;
}

/** Loot crate in ruins and camps. */
export function makeCrate(): THREE.Group {
  const g = sceneModel('crate', 0.9);
  // A mint strip so loot reads from a distance.
  g.add(mesh(new THREE.BoxGeometry(0.92, 0.04, 0.04), glow(P.mint, 1.2), 0, 0.92, 0.46));
  return g;
}

export function makeTent(): THREE.Group {
  const g = new THREE.Group();
  const t = mesh(new THREE.ConeGeometry(1.6, 2.4, 4), std(P.rust, { ...HIDE }), 0, 1.2, 0);
  t.rotation.y = Math.PI / 4;
  g.add(t);
  return g;
}

export function makeTotem(): THREE.Group {
  const g = new THREE.Group();
  g.add(mesh(new THREE.CylinderGeometry(0.2, 0.25, 2.6, 6), std(P.rust, { ...STALK }), 0, 1.3, 0));
  g.add(mesh(new THREE.BoxGeometry(0.7, 0.5, 0.3), std(P.bone, { ...ROCK }), 0, 2.4, 0));
  g.add(mesh(new THREE.SphereGeometry(0.1, 5, 4), glow(P.alarm, 2), -0.15, 2.45, 0.16), mesh(new THREE.SphereGeometry(0.1, 5, 4), glow(P.alarm, 2), 0.15, 2.45, 0.16));
  return g;
}

/** Ruined wall section, used by outposts and vaults. */
export function makeRuinWall(length: number, height: number): THREE.Mesh {
  return mesh(new THREE.BoxGeometry(length, height, 0.5), pieceMats.rust, 0, height / 2, 0);
}

/** Flat square slab (vault roofs). */
export function makeRuinSlab(size: number, thickness: number): THREE.Mesh {
  return mesh(new THREE.BoxGeometry(size, thickness, size), pieceMats.rust, 0, thickness / 2, 0);
}

/** Vault door: sealed until the Spore Key is used. */
export function makeVaultDoor(): THREE.Group {
  const g = new THREE.Group();
  const panel = mesh(new THREE.BoxGeometry(2.4, 3, 0.4), std(P.teal, { ...RUST }), 0, 1.5, 0);
  panel.name = PIECE_PART.panel;
  g.add(panel, mesh(new THREE.TorusGeometry(0.5, 0.08, 5, 12), glow(P.acid, 1.5), 0, 1.7, 0.22));
  return g;
}

const meteorMats = {
  crust: std(0x2a2226, { ...ROCK, roughness: 0.9 }),
  vein: glow(0xff7a2a, 1.6),
  scorch: new THREE.MeshBasicMaterial({ color: 0x120c0a, transparent: true, opacity: 0.6, depthWrite: false }),
};

/** A meteorite in its crater: a charred lump with glowing ore veins. Shares materials (disposeGeometry). */
export function makeMeteorite(): THREE.Group {
  const g = new THREE.Group();
  const rock = mesh(new THREE.DodecahedronGeometry(0.9, 0), meteorMats.crust, 0, 0.45, 0);
  rock.scale.set(1.2, 0.8, 1);
  g.add(rock);
  for (let i = 0; i < 5; i++) {
    const vein = mesh(new THREE.BoxGeometry(0.6, 0.06, 0.06), meteorMats.vein, Math.cos(i * 1.3) * 0.5, 0.5 + (i % 2) * 0.2, Math.sin(i * 1.3) * 0.5);
    vein.rotation.set(i, i * 0.7, 0.3);
    g.add(vein);
  }
  // The scorched ring of the crater.
  const ring = new THREE.Mesh(new THREE.RingGeometry(1.1, 2.4, 20), meteorMats.scorch);
  ring.rotation.x = -Math.PI / 2;
  ring.position.y = 0.05;
  g.add(ring);
  return g;
}

/** A meteor on its way down: a white-hot head. Shares materials (disposeGeometry). */
export function makeMeteor(): THREE.Mesh {
  const m = new THREE.Mesh(new THREE.IcosahedronGeometry(0.7, 0), meteorMats.vein);
  m.castShadow = false;
  return m;
}

export function makeCache(): THREE.Group {
  const g = new THREE.Group();
  g.add(mesh(new THREE.BoxGeometry(0.8, 0.6, 0.6), std(P.ink), 0, 0.3, 0));
  g.add(mesh(new THREE.BoxGeometry(0.82, 0.08, 0.62), glow(P.signal, 1.5), 0, 0.45, 0));
  const beam = new THREE.Mesh(
    new THREE.CylinderGeometry(0.15, 0.15, 40, 6, 1, true),
    new THREE.MeshBasicMaterial({ color: P.signal, transparent: true, opacity: 0.5, depthWrite: false }),
  );
  beam.position.y = 20;
  g.add(beam);
  return g;
}

/** Ground ring that grows to warn of an area attack. */
/** The recovery drone: a flat body on four rotor arms, with a mint beacon. Rotors spin via the `rotor` parts. Shares materials: dispose with disposeGeometry. */
export function makeDrone(): THREE.Group {
  const g = new THREE.Group();
  g.add(mesh(new THREE.BoxGeometry(0.7, 0.18, 0.7), pieceMats.dark, 0, 0, 0));
  g.add(mesh(new THREE.SphereGeometry(0.1, 8, 6), pieceMats.o2, 0, 0.14, 0));
  for (const [x, z] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) {
    g.add(mesh(new THREE.BoxGeometry(0.5, 0.05, 0.06), pieceMats.frame, x * 0.35, 0.05, z * 0.35));
    g.children[g.children.length - 1].rotation.y = x * z > 0 ? Math.PI / 4 : -Math.PI / 4;
    const rotor = mesh(new THREE.BoxGeometry(0.5, 0.02, 0.06), pieceMats.frame, x * 0.5, 0.12, z * 0.5);
    rotor.name = 'rotor';
    g.add(rotor);
  }
  return g;
}

/**
 * A telegraph: where an attack will land. Teeth point in from the rim, so it reads by shape as well as
 * colour; a colour-blind palette draws every telegraph in its one danger colour.
 */
export function makeWarningRing(radius: number, color: number = P.alarm): THREE.Mesh {
  const rim = new THREE.RingGeometry(Math.max(0.1, radius - 0.3), radius, 32);
  const teeth: THREE.BufferGeometry[] = [];
  const n = Math.max(6, Math.round(radius * 3));
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2;
    const w = Math.min(0.35, (Math.PI * radius) / n * 0.5);
    const t = new THREE.BufferGeometry().setFromPoints([
      new THREE.Vector3(Math.cos(a) * (radius - 0.3) - Math.sin(a) * w, Math.sin(a) * (radius - 0.3) + Math.cos(a) * w, 0),
      new THREE.Vector3(Math.cos(a) * (radius - 0.3) + Math.sin(a) * w, Math.sin(a) * (radius - 0.3) - Math.cos(a) * w, 0),
      new THREE.Vector3(Math.cos(a) * Math.max(0.05, radius - 0.95), Math.sin(a) * Math.max(0.05, radius - 0.95), 0),
    ]);
    teeth.push(t);
  }
  const geometry = mergeGeometries([rim.toNonIndexed(), ...teeth].map((g) => {
    g.deleteAttribute('uv');
    g.deleteAttribute('normal');
    return g;
  }));
  const ring = new THREE.Mesh(
    geometry,
    new THREE.MeshBasicMaterial({ color: signals === SIGNALS.standard ? color : signals.danger, transparent: true, opacity: 0.7, side: THREE.DoubleSide, depthWrite: false }),
  );
  ring.rotation.x = -Math.PI / 2;
  return ring;
}

/** A plain ring on the ground: where your own tool works, not a threat. */
export function makeMarkerRing(radius: number, color: number): THREE.Mesh {
  const ring = new THREE.Mesh(
    new THREE.RingGeometry(Math.max(0.1, radius - 0.3), radius, 32),
    new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.7, side: THREE.DoubleSide, depthWrite: false }),
  );
  ring.rotation.x = -Math.PI / 2;
  return ring;
}

/** Lingering toxic cloud (Leviathan, blob bursts). */
export function makeCloud(radius: number): THREE.Mesh {
  return new THREE.Mesh(
    new THREE.SphereGeometry(radius, 12, 8, 0, Math.PI * 2, 0, Math.PI / 2),
    new THREE.MeshBasicMaterial({ color: 0x8fb84a, transparent: true, opacity: 0.12, depthWrite: false }),
  );
}

/** Hatch in a vault floor: a dark shaft with a glowing rim. */
export function makeHatch(ink: number): THREE.Group {
  const g = new THREE.Group();
  const shaft = mesh(new THREE.CylinderGeometry(1.2, 1.2, 0.1, 16), std(P.night), 0, 0.05, 0);
  shaft.castShadow = false;
  g.add(shaft, mesh(new THREE.TorusGeometry(1.25, 0.1, 5, 20), glow(ink, 1.2), 0, 0.1, 0));
  g.children[1].rotation.x = Math.PI / 2;
  return g;
}

/** Surface entrance to a dungeon. Local +z is the open front; the solid body sits behind it. */
export function makeEntrance(kind: 'crypt' | 'icecave' | 'hive', ink: number): THREE.Group {
  const g = new THREE.Group();
  // Each body's front face sits at a different depth; the doorway goes just in front of it.
  const front = { crypt: 0.3, icecave: 0.8, hive: 1.4 }[kind];
  switch (kind) {
    case 'crypt': {
      const stone = std(P.plum, { ...ROCK });
      g.add(mesh(new THREE.BoxGeometry(4.8, 3.2, 2.8), stone, 0, 1.6, -1.2));
      g.add(mesh(new THREE.BoxGeometry(5.4, 0.5, 3.4), stone, 0, 3.4, -1.2));
      for (let i = 0; i < 4; i++) g.add(mesh(new THREE.SphereGeometry(0.35 + (i % 2) * 0.15, 7, 5), glow(ink, 0.8), -1.8 + i * 1.2, 3.75, -1 + (i % 2) * 0.6));
      break;
    }
    case 'icecave': {
      const ice = std(P.glacier, { ...ROCK });
      const rock = mesh(new THREE.DodecahedronGeometry(2.6, 0), ice, 0, 1.6, -1.4);
      rock.scale.set(1.1, 0.9, 0.8);
      g.add(rock);
      for (let i = 0; i < 3; i++) g.add(mesh(new THREE.ConeGeometry(0.3, 1.6 + i * 0.4, 5), glow(ink, 0.6), -1.2 + i * 1.2, 3.2, -1.2));
      break;
    }
    case 'hive': {
      const shell = std(P.rust, { ...HIDE });
      g.add(mesh(new THREE.SphereGeometry(2.8, 12, 8, 0, Math.PI * 2, 0, Math.PI / 2), shell, 0, 0, -1.2));
      for (let i = 0; i < 4; i++) {
        const spike = mesh(new THREE.ConeGeometry(0.25, 1.4, 5), glow(ink, 0.7), Math.cos(i * 1.6) * 1.6, 2.6, -1.2 + Math.sin(i * 1.6) * 1.2);
        spike.rotation.z = Math.cos(i * 1.6) * 0.4;
        g.add(spike);
      }
      break;
    }
  }
  g.add(mesh(new THREE.BoxGeometry(1.8, 2.4, 0.2), std(P.night), 0, 1.2, front));
  g.add(mesh(new THREE.TorusGeometry(1.1, 0.08, 5, 16, Math.PI), glow(ink, 1.4), 0, 2.2, front + 0.1));
  return g;
}

// ---------- dungeon interiors ----------

export interface InteriorInks {
  wall: number;
  floor: number;
  ceiling: number;
  glow: number;
  wallSurface: Surface;
  floorSurface: Surface;
}

/** Copies of shared surfaces with their own repeat: one texture tile per 4 m of world space. */
function tiled(s: Surface): Surface {
  const one = (t: THREE.Texture) => {
    const c = t.clone();
    c.repeat.set(1, 1);
    return c;
  };
  const arm = one(s.aoMap);
  return { map: one(s.map), normalMap: one(s.normalMap), aoMap: arm, roughnessMap: arm, metalnessMap: arm };
}

/** UVs from world position along the face's dominant axis, so patterns tile evenly whatever a box's size. */
function worldUvs(geo: THREE.BufferGeometry, tile: number): void {
  const pos = geo.getAttribute('position');
  const nor = geo.getAttribute('normal');
  const uv = new Float32Array(pos.count * 2);
  for (let i = 0; i < pos.count; i++) {
    const [x, y, z] = [pos.getX(i), pos.getY(i), pos.getZ(i)];
    const [nx, ny, nz] = [Math.abs(nor.getX(i)), Math.abs(nor.getY(i)), Math.abs(nor.getZ(i))];
    const [u, v] = ny >= nx && ny >= nz ? [x, z] : nx >= nz ? [z, y] : [x, y];
    uv.set([u / tile, v / tile], i * 2);
  }
  geo.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
}

/**
 * One dungeon's static interior: floors, walls, ceilings and glowing fixtures, merged into one mesh per
 * material so a whole dungeon costs a handful of draw calls.
 */
export function makeInterior(
  boxes: { x: number; z: number; hx: number; hz: number }[],
  rooms: { x: number; z: number }[],
  roomSize: number,
  wallHeight: number,
  inks: InteriorInks,
): THREE.Group {
  const parts: Record<'wall' | 'floor' | 'ceiling' | 'glow', THREE.BufferGeometry[]> = { wall: [], floor: [], ceiling: [], glow: [] };
  const box = (into: THREE.BufferGeometry[], w: number, h: number, d: number, x: number, y: number, z: number) => {
    const geo = new THREE.BoxGeometry(w, h, d);
    geo.translate(x, y, z);
    into.push(geo);
  };
  for (const b of boxes) box(parts.wall, b.hx * 2, wallHeight, b.hz * 2, b.x, wallHeight / 2, b.z);
  for (const r of rooms) {
    box(parts.floor, roomSize, 0.4, roomSize, r.x, -0.2, r.z);
    box(parts.ceiling, roomSize, 0.4, roomSize, r.x, wallHeight + 0.2, r.z);
    // Four glowing fixtures high in the corners light each room's silhouette.
    for (const [sx, sz] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) {
      const geo = new THREE.OctahedronGeometry(0.35, 0);
      geo.translate(r.x + sx * (roomSize / 2 - 1.1), wallHeight - 0.8, r.z + sz * (roomSize / 2 - 1.1));
      parts.glow.push(geo);
    }
  }
  const materials = {
    wall: std(inks.wall, { ...tiled(inks.wallSurface) }),
    floor: std(inks.floor, { ...tiled(inks.floorSurface) }),
    ceiling: std(inks.ceiling, { ...tiled(inks.wallSurface) }),
    glow: glow(inks.glow, 1.6),
  };
  const g = new THREE.Group();
  for (const key of Object.keys(parts) as (keyof typeof parts)[]) {
    const merged = mergeGeometries(parts[key].map((p) => (p.index ? p.toNonIndexed() : p)));
    if (!merged) throw new Error(`Could not merge dungeon ${key} geometry`);
    for (const p of parts[key]) p.dispose();
    worldUvs(merged, 4);
    const m = new THREE.Mesh(merged, materials[key]);
    m.receiveShadow = true;
    g.add(m);
  }
  return g;
}
