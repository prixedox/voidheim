// Low-poly mesh factories. Everything is built from primitives plus the shared surface textures.
import * as THREE from 'three';
import { P } from './palette';
import { GRID, ROOF_RISE, WALL_HEIGHT, type PieceKind } from '../sim/build';
import type { GearId } from '../sim/gear';
import type { NodeKind } from '../sim/nodes';
import type { CreatureKind } from '../sim/creatures';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { FLOOR_PLATE, HIDE, HULL, PANEL, ROCK, RUST, STALK, SUIT, type Surface } from './textures';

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

export interface AstronautParts {
  root: THREE.Group;
  /** Right hand: weapons and tools. */
  tool: THREE.Group;
  /** Left hand: shields. */
  offhand: THREE.Group;
  helmet: THREE.MeshStandardMaterial;
  torso: THREE.MeshStandardMaterial;
  legs: THREE.MeshStandardMaterial;
  cloak: THREE.Mesh;
}

export function makeAstronaut(): AstronautParts {
  const root = new THREE.Group();
  const helmet = std(P.cream, { ...SUIT });
  const torso = std(P.cream, { ...SUIT });
  const legs = std(P.cream, { ...SUIT });
  const trim = std(P.signal);
  root.add(mesh(new THREE.CapsuleGeometry(0.38, 0.7, 4, 8), torso, 0, 0.9, 0));
  root.add(mesh(new THREE.SphereGeometry(0.32, 10, 8), helmet, 0, 1.65, 0));
  root.add(mesh(new THREE.SphereGeometry(0.22, 10, 6, 0, Math.PI), glow(P.mint, 0.8), 0, 1.66, 0.14));
  root.add(mesh(new THREE.BoxGeometry(0.5, 0.6, 0.3), trim, 0, 1.05, -0.38));
  root.add(mesh(new THREE.CapsuleGeometry(0.12, 0.45, 3, 6), legs, -0.22, 0.35, 0));
  root.add(mesh(new THREE.CapsuleGeometry(0.12, 0.45, 3, 6), legs, 0.22, 0.35, 0));
  const cloak = mesh(new THREE.BoxGeometry(0.75, 1.1, 0.06), std(P.ice, { ...HIDE }), 0, 0.85, -0.58);
  cloak.rotation.x = 0.12;
  cloak.visible = false;
  root.add(cloak);
  const tool = new THREE.Group();
  tool.position.set(0.48, 1.05, 0.15);
  const offhand = new THREE.Group();
  offhand.position.set(-0.5, 1.0, 0.2);
  root.add(tool, offhand);
  return { root, tool, offhand, helmet, torso, legs, cloak };
}

/** Armor tint by the tier of what is worn in that slot (null = bare suit). */
export const ARMOR_TINT: Record<string, number> = {
  hide: P.peach, duralloy: P.ochre, ironite: P.slate, frost: P.ice, crystal: P.crystal,
};

// ---------- gear ----------

const GEAR_LOOK: Partial<Record<GearId, { color: number; glow?: boolean; shape: 'blade' | 'club' | 'spear' | 'pick' | 'axe' | 'caster' | 'tool' }>> = {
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
    case 'caster':
      g.add(mesh(new THREE.BoxGeometry(0.1, 0.12, 0.6), head, 0, 0.1, 0.1), mesh(new THREE.BoxGeometry(0.7, 0.05, 0.05), grip, 0, 0.12, 0.35));
      break;
    default:
      g.add(handle(0.4), mesh(new THREE.BoxGeometry(0.1, 0.8, 0.1), head, 0, 0.55, 0));
  }
  g.rotation.x = Math.PI / 2.6;
  return g;
}

// ---------- resource nodes (instanced) ----------

export interface NodePart {
  geometry: THREE.BufferGeometry;
  material: THREE.Material;
  matrix: THREE.Matrix4;
}

const part = (geometry: THREE.BufferGeometry, material: THREE.Material, x = 0, y = 0, z = 0, rx = 0, ry = 0, rz = 0, s = 1): NodePart => ({
  geometry, material,
  matrix: new THREE.Matrix4().compose(new THREE.Vector3(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(rx, ry, rz)), new THREE.Vector3(s, s, s)),
});

const ROCK_MAT = std(0xffffff, { ...ROCK });
/** Instanced nodes using this material get a per-biome tint. */
export const NODE_ROCK_MATERIAL: THREE.Material = ROCK_MAT;

const nodeMats = {
  stalk: std(P.lavender, { ...STALK }),
  cap: glow(P.coral, 0.6),
  treeStalk: std(P.lavender, { ...STALK }),
  treeCap: glow(P.magenta, 0.35),
  rock: ROCK_MAT,
  vein: (c: number) => glow(c, 1.2),
  crystal: toon({ color: P.crystal, emissive: P.magenta, emissiveIntensity: 1.4, transparent: true, opacity: 0.85 }),
  leaf: std(P.teal),
  berry: glow(P.mint, 1.2),
  pod: glow(P.magenta, 0.8),
  fern: glow(P.mint, 0.5),
  moss: std(P.sage),
  tuber: std(P.ochre),
  salvage: std(P.rust, { ...RUST }),
  egg: std(P.ice),
  bone: std(P.bone, { ...ROCK }),
  obsidian: std(P.ink),
};

/** Parts for one node of each kind, in node-local space (scale 1). Instanced by World. */
export function nodeParts(kind: NodeKind): NodePart[] {
  switch (kind) {
    case 'shroom':
      return [part(new THREE.CylinderGeometry(0.18, 0.3, 3.5, 6), nodeMats.stalk, 0, 1.75), part(new THREE.SphereGeometry(1.3, 8, 5, 0, Math.PI * 2, 0, Math.PI / 2), nodeMats.cap, 0, 3.4)];
    case 'sporetree':
      return [
        part(new THREE.CylinderGeometry(0.5, 0.9, 11, 7), nodeMats.treeStalk, 0, 5.5),
        part(new THREE.SphereGeometry(4, 10, 6, 0, Math.PI * 2, 0, Math.PI / 2), nodeMats.treeCap, 0, 10.6),
        part(new THREE.SphereGeometry(2.2, 8, 5, 0, Math.PI * 2, 0, Math.PI / 2), nodeMats.treeCap, 1.5, 6.5, 0.5, 0, 0, -0.5),
      ];
    case 'rock':
      return [part(new THREE.DodecahedronGeometry(1.1, 0), nodeMats.rock, 0, 0.4)];
    case 'obsidian':
      return [part(new THREE.OctahedronGeometry(1.2, 0), nodeMats.obsidian, 0, 0.6, 0, 0.3, 0, 0.2)];
    case 'ferrite':
    case 'stannite':
    case 'argentite': {
      const c = kind === 'ferrite' ? P.signal : kind === 'stannite' ? P.mint : P.ice;
      return [
        part(new THREE.DodecahedronGeometry(1.15, 0), nodeMats.rock, 0, 0.5),
        part(new THREE.OctahedronGeometry(0.35, 0), nodeMats.vein(c), 0.45, 0.95, 0.3),
        part(new THREE.OctahedronGeometry(0.25, 0), nodeMats.vein(c), -0.55, 0.75, -0.2),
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
      return [part(new THREE.TetrahedronGeometry(0.25, 0), nodeMats.rock, 0, 0.12), part(new THREE.TetrahedronGeometry(0.18, 0), nodeMats.rock, 0.25, 0.08, 0.1, 1, 0, 0)];
    case 'berry':
      return [part(new THREE.IcosahedronGeometry(0.6, 0), nodeMats.leaf, 0, 0.5), part(new THREE.IcosahedronGeometry(0.12, 0), nodeMats.berry, 0.35, 0.8, 0.2), part(new THREE.IcosahedronGeometry(0.12, 0), nodeMats.berry, -0.3, 0.7, -0.25)];
    case 'oxyfern':
      return [0, 1, 2].map((i) => part(new THREE.ConeGeometry(0.12, 1.1, 4), nodeMats.fern, Math.cos(i * 2.1) * 0.15, 0.5, Math.sin(i * 2.1) * 0.15, Math.cos(i * 2.1) * 0.3, 0, Math.sin(i * 2.1) * 0.3));
    case 'sporepod':
      return [part(new THREE.CylinderGeometry(0.05, 0.08, 0.6, 5), nodeMats.stalk, 0, 0.3), part(new THREE.SphereGeometry(0.22, 7, 5), nodeMats.pod, 0, 0.65)];
    case 'moss':
      return [part(new THREE.SphereGeometry(0.5, 7, 4, 0, Math.PI * 2, 0, Math.PI / 2), nodeMats.moss)];
    case 'tuber':
      return [part(new THREE.ConeGeometry(0.25, 0.7, 5), nodeMats.leaf, 0, 0.35), part(new THREE.SphereGeometry(0.2, 6, 4), nodeMats.tuber, 0, 0.05)];
    case 'egg':
      return [part(new THREE.SphereGeometry(0.45, 9, 7), nodeMats.egg, 0, 0.55, 0, 0, 0, 0, 1)];
    case 'bone':
      return [part(new THREE.CylinderGeometry(0.08, 0.1, 1, 5), nodeMats.bone, 0, 0.1, 0, 0, 0, Math.PI / 2), part(new THREE.SphereGeometry(0.14, 5, 4), nodeMats.bone, 0.5, 0.1)];
  }
}

// ---------- creatures ----------

function bug(g: THREE.Group, s: number, bodyMat: THREE.Material, eyeMat: THREE.Material): void {
  g.add(mesh(new THREE.SphereGeometry(0.7 * s, 8, 6), bodyMat, 0, 0.8 * s, 0));
  g.add(mesh(new THREE.SphereGeometry(0.45 * s, 8, 6), bodyMat, 0, 0.95 * s, 0.75 * s));
  g.add(mesh(new THREE.SphereGeometry(0.1 * s, 6, 4), eyeMat, -0.18 * s, 1.1 * s, 1.12 * s));
  g.add(mesh(new THREE.SphereGeometry(0.1 * s, 6, 4), eyeMat, 0.18 * s, 1.1 * s, 1.12 * s));
  for (let i = 0; i < 6; i++) {
    const side = i < 3 ? -1 : 1;
    const leg = mesh(new THREE.CylinderGeometry(0.05 * s, 0.03 * s, 1.1 * s, 4), bodyMat, side * 0.7 * s, 0.4 * s, ((i % 3) - 1) * 0.45 * s);
    leg.rotation.z = side * 0.9;
    g.add(leg);
  }
}

function humanoid(g: THREE.Group, s: number, bodyMat: THREE.Material, eyeMat: THREE.Material): void {
  g.add(mesh(new THREE.CapsuleGeometry(0.35 * s, 0.7 * s, 3, 7), bodyMat, 0, 1.1 * s, 0));
  g.add(mesh(new THREE.SphereGeometry(0.28 * s, 7, 6), bodyMat, 0, 1.85 * s, 0.05 * s));
  g.add(mesh(new THREE.SphereGeometry(0.07 * s, 5, 4), eyeMat, -0.1 * s, 1.9 * s, 0.28 * s));
  g.add(mesh(new THREE.SphereGeometry(0.07 * s, 5, 4), eyeMat, 0.1 * s, 1.9 * s, 0.28 * s));
  for (const side of [-1, 1]) {
    const arm = mesh(new THREE.CapsuleGeometry(0.1 * s, 0.7 * s, 3, 5), bodyMat, side * 0.5 * s, 1.15 * s, 0.1 * s);
    arm.rotation.x = -0.4;
    g.add(arm, mesh(new THREE.CapsuleGeometry(0.12 * s, 0.6 * s, 3, 5), bodyMat, side * 0.2 * s, 0.4 * s, 0));
  }
}

function quadruped(g: THREE.Group, s: number, bodyMat: THREE.Material, eyeMat: THREE.Material, neck = 0.5): void {
  const body = mesh(new THREE.CapsuleGeometry(0.4 * s, 1.0 * s, 4, 8), bodyMat, 0, 1.0 * s, 0);
  body.rotation.x = Math.PI / 2;
  g.add(body);
  g.add(mesh(new THREE.SphereGeometry(0.3 * s, 7, 6), bodyMat, 0, (1.2 + neck) * s, 0.85 * s));
  g.add(mesh(new THREE.SphereGeometry(0.06 * s, 5, 4), eyeMat, -0.12 * s, (1.3 + neck) * s, 1.1 * s));
  g.add(mesh(new THREE.SphereGeometry(0.06 * s, 5, 4), eyeMat, 0.12 * s, (1.3 + neck) * s, 1.1 * s));
  for (const [x, z] of [[-1, 1], [1, 1], [-1, -1], [1, -1]]) g.add(mesh(new THREE.CylinderGeometry(0.08 * s, 0.06 * s, 0.9 * s, 5), bodyMat, x * 0.28 * s, 0.45 * s, z * 0.55 * s));
}

export function makeCreature(kind: CreatureKind): THREE.Group {
  const g = new THREE.Group();
  const hide = (c: number) => std(c, { ...HIDE });
  const eyeY = glow(P.sun, 2);
  switch (kind) {
    case 'skitter': bug(g, 0.6, hide(P.teal), eyeY); break;
    case 'brute': bug(g, 1.3, hide(P.violet), eyeY); break;
    case 'mother': {
      bug(g, 2.2, hide(P.rust), glow(P.signal, 2));
      const sac = glow(P.signal, 0.6);
      for (let i = 0; i < 4; i++) g.add(mesh(new THREE.SphereGeometry(0.62, 6, 5), sac, ((i % 2) - 0.5) * 1.54, 1.98, -1.32 - (i >> 1) * 0.77));
      break;
    }
    case 'queen': {
      bug(g, 3, hide(P.plum), glow(P.alarm, 2));
      const spikeMat = glow(P.crystal, 1);
      for (let i = 0; i < 5; i++) {
        const spike = mesh(new THREE.ConeGeometry(0.3, 1.8, 5), spikeMat, (i - 2) * 0.9, 4.35, -0.3);
        spike.rotation.x = -0.4;
        g.add(spike);
      }
      break;
    }
    case 'drifter': {
      quadruped(g, 1, hide(P.peach), glow(P.mint, 1.5));
      g.add(mesh(new THREE.CylinderGeometry(0.03, 0.03, 0.6, 4), glow(P.ice, 1.5), 0, 2.1, 0.8));
      break;
    }
    case 'ice_stalker': quadruped(g, 1.1, hide(P.ice), glow(P.glacier, 2), 0.1); break;
    case 'sporeling': {
      g.add(mesh(new THREE.CylinderGeometry(0.25, 0.35, 0.9, 6), std(P.lavender, { ...STALK }), 0, 0.45, 0));
      g.add(mesh(new THREE.SphereGeometry(0.6, 8, 5, 0, Math.PI * 2, 0, Math.PI / 2), glow(P.acid, 0.5), 0, 0.85, 0));
      g.add(mesh(new THREE.SphereGeometry(0.08, 5, 4), eyeY, -0.12, 0.65, 0.27), mesh(new THREE.SphereGeometry(0.08, 5, 4), eyeY, 0.12, 0.65, 0.27));
      break;
    }
    case 'stalker': humanoid(g, 1.15, hide(P.ink), glow(P.mint, 2)); break;
    case 'husk': humanoid(g, 1, hide(P.sage), glow(P.acid, 1.5)); break;
    case 'scavenger': {
      humanoid(g, 0.85, hide(P.rust), glow(P.alarm, 2));
      g.add(mesh(new THREE.BoxGeometry(0.4, 0.3, 0.1), std(P.bone, { ...ROCK }), 0, 1.6, 0.25));
      break;
    }
    case 'golem': {
      const rock = std(P.slate, { ...ROCK });
      g.add(mesh(new THREE.BoxGeometry(1.6, 1.8, 1.1), rock, 0, 2.4, 0), mesh(new THREE.BoxGeometry(0.8, 0.7, 0.7), rock, 0, 3.6, 0.1));
      for (const side of [-1, 1]) g.add(mesh(new THREE.BoxGeometry(0.6, 2, 0.6), rock, side * 1.1, 2.0, 0), mesh(new THREE.BoxGeometry(0.6, 1.4, 0.6), rock, side * 0.45, 0.7, 0));
      g.add(mesh(new THREE.OctahedronGeometry(0.4, 0), glow(P.ice, 1.5), 0.4, 3.4, -0.4), mesh(new THREE.SphereGeometry(0.12, 5, 4), glow(P.ice, 2), 0, 3.7, 0.46));
      break;
    }
    case 'shardback': {
      bug(g, 1.1, hide(P.rust), eyeY);
      for (let i = 0; i < 4; i++) {
        const c = mesh(new THREE.ConeGeometry(0.25, 1, 4), nodeMats.crystal, (i - 1.5) * 0.3, 1.5, -0.1);
        c.rotation.z = (i - 1.5) * 0.3;
        g.add(c);
      }
      break;
    }
    case 'leech': {
      const body = hide(P.teal);
      for (let i = 0; i < 4; i++) g.add(mesh(new THREE.SphereGeometry(0.35 - i * 0.05, 7, 5), body, 0, 0.3, 0.5 - i * 0.45));
      g.add(mesh(new THREE.TorusGeometry(0.2, 0.06, 4, 8), glow(P.alarm, 1), 0, 0.3, 0.8));
      break;
    }
    case 'blob': {
      g.add(mesh(new THREE.SphereGeometry(0.9, 10, 8), toon({ color: P.acid, emissive: P.teal, emissiveIntensity: 0.6, transparent: true, opacity: 0.75 }), 0, 0.9, 0));
      g.add(mesh(new THREE.SphereGeometry(0.3, 6, 5), glow(P.acid, 1.5), 0, 0.9, 0));
      break;
    }
    case 'elder': {
      const trunk = std(P.violet, { ...STALK });
      g.add(mesh(new THREE.CylinderGeometry(1.2, 2, 8, 8), trunk, 0, 4, 0));
      g.add(mesh(new THREE.SphereGeometry(5, 12, 7, 0, Math.PI * 2, 0, Math.PI / 2), glow(P.magenta, 0.5), 0, 7.6, 0));
      for (const side of [-1, 1]) {
        const arm = mesh(new THREE.CylinderGeometry(0.4, 0.6, 5, 6), trunk, side * 2.2, 4.5, 0.8);
        arm.rotation.z = side * 0.9;
        g.add(arm);
      }
      g.add(mesh(new THREE.SphereGeometry(0.35, 6, 5), glow(P.acid, 2), -0.6, 6, 1.3), mesh(new THREE.SphereGeometry(0.35, 6, 5), glow(P.acid, 2), 0.6, 6, 1.3));
      break;
    }
    case 'leviathan': {
      g.add(mesh(new THREE.SphereGeometry(3.4, 12, 9), toon({ color: P.sage, emissive: P.teal, emissiveIntensity: 0.6, ...HIDE }), 0, 3, 0));
      for (let i = 0; i < 6; i++) {
        const a = (i / 6) * Math.PI * 2;
        const t = mesh(new THREE.CylinderGeometry(0.3, 0.15, 3.5, 5), hide(P.teal), Math.cos(a) * 3, 0.9, Math.sin(a) * 3);
        t.rotation.set(Math.sin(a) * 0.7, 0, -Math.cos(a) * 0.7);
        g.add(t);
      }
      for (const x of [-1, 0, 1]) g.add(mesh(new THREE.SphereGeometry(0.4, 6, 5), glow(P.sun, 2), x * 0.9, 4.3, 2.8));
      break;
    }
    case 'warden': {
      humanoid(g, 1.6, std(P.violet, { ...STALK }), glow(P.acid, 2));
      g.add(mesh(new THREE.SphereGeometry(1.4, 10, 6, 0, Math.PI * 2, 0, Math.PI / 2), glow(P.magenta, 0.5), 0, 3.3, 0));
      break;
    }
    case 'sentinel': {
      const plate = std(P.teal, { ...RUST });
      humanoid(g, 1.7, plate, glow(P.acid, 2.5));
      for (const side of [-1, 1]) g.add(mesh(new THREE.BoxGeometry(0.8, 0.4, 0.9), std(P.rust, { ...RUST }), side * 0.75, 2.6, 0));
      break;
    }
    case 'matriarch': {
      quadruped(g, 1.5, hide(P.ice), glow(P.glacier, 2.5), 0.2);
      for (const side of [-1, 1]) {
        const fang = mesh(new THREE.ConeGeometry(0.12, 0.7, 4), std(P.bone), side * 0.18, 1.55, 1.75);
        fang.rotation.x = Math.PI;
        g.add(fang);
      }
      break;
    }
    case 'tyrant': {
      bug(g, 2, hide(P.plum), glow(P.alarm, 2));
      for (let i = 0; i < 6; i++) {
        const spike = mesh(new THREE.ConeGeometry(0.25, 1.6, 5), nodeMats.crystal, (i - 2.5) * 0.55, 2.8, -0.4);
        spike.rotation.x = -0.3;
        g.add(spike);
      }
      break;
    }
    case 'wyrm': {
      const scale = hide(P.ice);
      const body = mesh(new THREE.CapsuleGeometry(1.1, 4, 5, 9), scale, 0, 2.4, 0);
      body.rotation.x = Math.PI / 2;
      const neck = mesh(new THREE.CapsuleGeometry(0.5, 2.2, 4, 7), scale, 0, 3.6, 3);
      neck.rotation.x = 0.9;
      g.add(body, neck, mesh(new THREE.ConeGeometry(0.7, 1.8, 6), scale, 0, 4.4, 4.6));
      const tail = mesh(new THREE.ConeGeometry(0.6, 4, 6), scale, 0, 2.2, -4.2);
      tail.rotation.x = -Math.PI / 2;
      g.add(tail);
      const wing = toon({ color: P.ice, side: THREE.DoubleSide, transparent: true, opacity: 0.85 });
      for (const side of [-1, 1]) {
        const w = mesh(new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(0, 0, 1.5), new THREE.Vector3(side * 6, 1.2, -0.5), new THREE.Vector3(0, 0, -1.8)]), wing, side * 0.8, 3, 0);
        w.geometry.computeVertexNormals();
        w.name = side < 0 ? 'wingL' : 'wingR';
        g.add(w);
      }
      g.add(mesh(new THREE.SphereGeometry(0.18, 5, 4), glow(P.glacier, 2.5), -0.35, 4.6, 4.7), mesh(new THREE.SphereGeometry(0.18, 5, 4), glow(P.glacier, 2.5), 0.35, 4.6, 4.7));
      break;
    }
  }
  return g;
}

/** Floating star badges over upgraded creatures. */
export function makeStars(n: number, height: number): THREE.Group {
  const g = new THREE.Group();
  const mat = glow(P.sun, 2);
  for (let i = 0; i < n; i++) g.add(mesh(new THREE.OctahedronGeometry(0.14, 0), mat, (i - (n - 1) / 2) * 0.35, height, 0));
  return g;
}

// ---------- projectiles ----------

export type ProjectileKind = 'bolt' | 'spore' | 'acid' | 'ice' | 'rock' | 'blood';

export function makeProjectile(kind: ProjectileKind): THREE.Mesh {
  const looks: Record<ProjectileKind, [THREE.BufferGeometry, number]> = {
    bolt: [new THREE.CylinderGeometry(0.03, 0.03, 0.7, 4), P.cream],
    spore: [new THREE.SphereGeometry(0.22, 6, 5), P.acid],
    acid: [new THREE.SphereGeometry(0.3, 6, 5), P.acid],
    ice: [new THREE.OctahedronGeometry(0.3, 0), P.ice],
    rock: [new THREE.DodecahedronGeometry(0.4, 0), P.slate],
    blood: [new THREE.SphereGeometry(0.25, 6, 5), P.alarm],
  };
  const [geo, color] = looks[kind];
  const m = new THREE.Mesh(geo, glow(color, kind === 'rock' ? 0.2 : 1.5));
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
  portal: toon({ color: P.crystal, emissive: P.violet, emissiveIntensity: 1.5, transparent: true, opacity: 0.6, side: THREE.DoubleSide }),
  rust: std(P.rust, { ...RUST }),
};

/** The child that animates or changes per state: door panel, heater flame, plot crop, portal surface. */
export const PIECE_PART = { panel: 'panel', flame: 'flame', crop: 'crop', surface: 'surface' } as const;

export function makePiece(kind: PieceKind): THREE.Group {
  const g = new THREE.Group();
  const W = WALL_HEIGHT;
  switch (kind) {
    case 'floor':
      g.add(mesh(new THREE.BoxGeometry(GRID, 0.2, GRID), pieceMats.floor, 0, 0.1, 0));
      break;
    case 'wall':
      g.add(mesh(new THREE.BoxGeometry(GRID, W, 0.3), pieceMats.wall, 0, W / 2, 0));
      g.add(mesh(new THREE.BoxGeometry(GRID, 0.12, 0.32), pieceMats.stripe, 0, 2.1, 0));
      break;
    case 'half_wall':
      g.add(mesh(new THREE.BoxGeometry(GRID, 1.3, 0.3), pieceMats.wall, 0, 0.65, 0));
      g.add(mesh(new THREE.BoxGeometry(GRID, 0.08, 0.32), pieceMats.stripe, 0, 1.25, 0));
      break;
    case 'window_wall':
      g.add(mesh(new THREE.BoxGeometry(GRID, 1.0, 0.3), pieceMats.wall, 0, 0.5, 0));
      g.add(mesh(new THREE.BoxGeometry(GRID, 0.6, 0.3), pieceMats.wall, 0, W - 0.3, 0));
      g.add(mesh(new THREE.BoxGeometry(0.3, 1.0, 0.3), pieceMats.wall, -0.85, 1.5, 0), mesh(new THREE.BoxGeometry(0.3, 1.0, 0.3), pieceMats.wall, 0.85, 1.5, 0));
      g.add(mesh(new THREE.BoxGeometry(1.4, 1.0, 0.05), pieceMats.glass, 0, 1.5, 0));
      break;
    case 'door': {
      const frame = pieceMats.dark;
      g.add(mesh(new THREE.BoxGeometry(0.2, W, 0.34), frame, -GRID / 2 + 0.1, W / 2, 0));
      g.add(mesh(new THREE.BoxGeometry(0.2, W, 0.34), frame, GRID / 2 - 0.1, W / 2, 0));
      g.add(mesh(new THREE.BoxGeometry(GRID, 0.3, 0.34), frame, 0, W - 0.15, 0));
      // Hinged on the left post; Base rotates this group to open the door.
      const panel = new THREE.Group();
      panel.name = PIECE_PART.panel;
      panel.position.set(-GRID / 2 + 0.2, 0, 0);
      panel.add(mesh(new THREE.BoxGeometry(GRID - 0.4, W - 0.3, 0.12), pieceMats.wall, (GRID - 0.4) / 2, (W - 0.3) / 2, 0));
      panel.add(mesh(new THREE.BoxGeometry(0.5, 0.1, 0.14), pieceMats.stripe, (GRID - 0.4) / 2, 1.3, 0));
      g.add(panel);
      break;
    }
    case 'ramp':
    case 'roof': {
      const rise = kind === 'roof' ? ROOF_RISE : W;
      const length = Math.hypot(GRID, rise);
      const slab = mesh(new THREE.BoxGeometry(GRID, kind === 'roof' ? 0.12 : 0.2, length), kind === 'roof' ? pieceMats.wall : pieceMats.floor, 0, rise / 2, 0);
      // Climbs toward +z: tilt the +z end up.
      slab.rotation.x = -Math.atan2(rise, GRID);
      g.add(slab);
      if (kind === 'ramp') for (let i = 0; i < 5; i++) g.add(mesh(new THREE.BoxGeometry(GRID, 0.06, 0.08), pieceMats.stripe, 0, 0.2 + (i + 0.5) * (W / 5), -GRID / 2 + (i + 0.5) * (GRID / 5)));
      break;
    }
    case 'pillar':
      g.add(mesh(new THREE.CylinderGeometry(0.2, 0.22, W, 6), pieceMats.timber, 0, W / 2, 0));
      break;
    case 'spike_wall':
      g.add(mesh(new THREE.BoxGeometry(GRID, 0.4, 0.4), pieceMats.dark, 0, 0.2, 0));
      for (let i = 0; i < 5; i++) {
        const s = mesh(new THREE.ConeGeometry(0.12, 1.8, 4), pieceMats.spike, -0.8 + i * 0.4, 1.1, 0);
        s.rotation.x = (i % 2 ? 1 : -1) * 0.5;
        g.add(s);
      }
      break;
    case 'generator':
      g.add(mesh(new THREE.CylinderGeometry(0.6, 0.7, 0.5, 8), pieceMats.dark, 0, 0.25, 0));
      g.add(mesh(new THREE.CylinderGeometry(0.35, 0.35, 1.4, 8), pieceMats.o2, 0, 1.2, 0));
      g.add(mesh(new THREE.CylinderGeometry(0.5, 0.5, 0.15, 8), pieceMats.dark, 0, 1.95, 0));
      break;
    case 'fabricator':
      g.add(mesh(new THREE.BoxGeometry(1.2, 1, 1.2), pieceMats.dark, 0, 0.5, 0));
      g.add(mesh(new THREE.BoxGeometry(0.9, 0.5, 0.05), pieceMats.screen, 0, 1.1, 0.4));
      g.add(mesh(new THREE.CylinderGeometry(0.06, 0.06, 0.8, 5), pieceMats.stripe, 0.5, 1.4, -0.4));
      break;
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
      g.add(mesh(new THREE.CylinderGeometry(0.45, 0.55, 0.7, 8), pieceMats.dark, 0, 0.35, 0));
      const flame = mesh(new THREE.ConeGeometry(0.3, 0.7, 6), pieceMats.fire, 0, 1.0, 0);
      flame.name = PIECE_PART.flame;
      flame.castShadow = false;
      g.add(flame);
      break;
    }
    case 'lamp':
      g.add(mesh(new THREE.CylinderGeometry(0.05, 0.08, 1.8, 5), pieceMats.dark, 0, 0.9, 0));
      g.add(mesh(new THREE.SphereGeometry(0.22, 8, 6), pieceMats.lamp, 0, 1.9, 0));
      break;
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
    case 'sled':
      g.add(mesh(new THREE.BoxGeometry(1.4, 0.3, 2.4), pieceMats.dark, 0, 0.55, 0));
      g.add(mesh(new THREE.BoxGeometry(1.0, 0.5, 0.8), pieceMats.floor, 0, 0.9, -0.5));
      g.add(mesh(new THREE.BoxGeometry(1.5, 0.08, 2.5), pieceMats.o2, 0, 0.3, 0));
      break;
  }
  return g;
}

// ---------- world features ----------

export function makeCrashPod(): THREE.Group {
  const g = new THREE.Group();
  const hull = std(P.cream, { ...HULL });
  const pod = mesh(new THREE.CapsuleGeometry(1.6, 3, 6, 12), hull, 0, 1.4, 0);
  pod.rotation.set(Math.PI / 2 - 0.35, 0, 0.3);
  g.add(pod);
  const scorch = mesh(new THREE.CircleGeometry(4.5, 16), toon({ color: P.ink }), 0, 0.03, 0);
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

/** Boss altar: a ring of bone ribs around a plinth where the offering goes. */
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
  g.add(mesh(new THREE.OctahedronGeometry(0.5, 0), glow(P.mint, 2), 0, 7.6, 0));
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
  const g = new THREE.Group();
  g.add(mesh(new THREE.BoxGeometry(0.9, 0.6, 0.6), pieceMats.rust, 0, 0.3, 0));
  g.add(mesh(new THREE.BoxGeometry(0.92, 0.06, 0.62), glow(P.mint, 1.2), 0, 0.5, 0));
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
export function makeWarningRing(radius: number, color: number = P.alarm): THREE.Mesh {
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
    new THREE.MeshBasicMaterial({ color: P.acid, transparent: true, opacity: 0.22, depthWrite: false }),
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
