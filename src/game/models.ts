// Low-poly mesh factories. Everything is built from primitives — no asset files.
import * as THREE from 'three';
import { GRID, WALL_HEIGHT, type PieceKind } from '../sim/build';
import { FLOOR_PLATE, HIDE, HULL, PANEL, ROCK, STALK, SUIT } from './textures';

const std = (color: number, extra: THREE.MeshStandardMaterialParameters = {}) =>
  new THREE.MeshStandardMaterial({ color, roughness: 0.8, flatShading: true, ...extra });
const glow = (color: number, intensity = 1.5) =>
  new THREE.MeshStandardMaterial({ color, emissive: color, emissiveIntensity: intensity, flatShading: true });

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

export function makeAstronaut(): { root: THREE.Group; tool: THREE.Group } {
  const root = new THREE.Group();
  const suit = std(0xf2f0ea, { ...SUIT });
  const trim = std(0xff7a1a);
  root.add(mesh(new THREE.CapsuleGeometry(0.38, 0.7, 4, 8), suit, 0, 0.9, 0));
  root.add(mesh(new THREE.SphereGeometry(0.32, 10, 8), suit, 0, 1.65, 0));
  root.add(mesh(new THREE.SphereGeometry(0.22, 10, 6, 0, Math.PI), glow(0x40d8ff, 0.8), 0, 1.66, 0.14));
  root.add(mesh(new THREE.BoxGeometry(0.5, 0.6, 0.3), trim, 0, 1.05, -0.38)); // O2 pack
  root.add(mesh(new THREE.CapsuleGeometry(0.12, 0.45, 3, 6), suit, -0.22, 0.35, 0));
  root.add(mesh(new THREE.CapsuleGeometry(0.12, 0.45, 3, 6), suit, 0.22, 0.35, 0));
  const tool = new THREE.Group();
  tool.position.set(0.48, 1.05, 0.15);
  root.add(tool);
  return { root, tool };
}

const TOOL_COLORS: Record<string, number> = {
  multitool: 0x9aa3ad,
  ferrite_drill: 0xb5643c,
  plasma_cutter: 0x52f2c6,
  crystal_lance: 0xc77dff,
};

export function makeToolMesh(toolId: string): THREE.Object3D {
  const g = new THREE.Group();
  const color = TOOL_COLORS[toolId] ?? 0xffffff;
  const length = toolId === 'crystal_lance' ? 1.6 : 0.8;
  g.add(mesh(new THREE.CylinderGeometry(0.05, 0.05, 0.4, 6), std(0x333840), 0, 0, 0));
  const head = mesh(new THREE.BoxGeometry(0.1, length, 0.1), toolId === 'multitool' ? std(color) : glow(color, 0.9), 0, length / 2 + 0.15, 0);
  g.add(head);
  g.rotation.x = Math.PI / 2.6;
  return g;
}

export type NodeKind = 'shroom' | 'rock' | 'ferrite' | 'crystal';

const nodeMats = {
  stalk: std(0xcfb8e8, { ...STALK }),
  cap: glow(0xff4fd8, 0.6),
  rock: std(0x8a8494, { ...ROCK }),
  ferrite: std(0x6b5048, { ...ROCK }),
  ferriteVein: glow(0xff8a3d, 1.2),
  crystal: new THREE.MeshStandardMaterial({
    color: 0x7af0ff,
    emissive: 0x2ab8ff,
    emissiveIntensity: 1.4,
    transparent: true,
    opacity: 0.85,
    flatShading: true,
  }),
};

export function makeNode(kind: NodeKind, scale: number): THREE.Group {
  const g = new THREE.Group();
  switch (kind) {
    case 'shroom': {
      const h = 2.5 + scale * 2;
      g.add(mesh(new THREE.CylinderGeometry(0.18, 0.3, h, 6), nodeMats.stalk, 0, h / 2, 0));
      g.add(mesh(new THREE.SphereGeometry(1 + scale * 0.6, 8, 5, 0, Math.PI * 2, 0, Math.PI / 2), nodeMats.cap, 0, h - 0.1, 0));
      break;
    }
    case 'rock':
      g.add(mesh(new THREE.DodecahedronGeometry(0.8 + scale * 0.5, 0), nodeMats.rock, 0, 0.4, 0));
      break;
    case 'ferrite':
      g.add(mesh(new THREE.DodecahedronGeometry(0.9 + scale * 0.4, 0), nodeMats.ferrite, 0, 0.5, 0));
      g.add(mesh(new THREE.OctahedronGeometry(0.35, 0), nodeMats.ferriteVein, 0.4, 0.9, 0.3));
      g.add(mesh(new THREE.OctahedronGeometry(0.25, 0), nodeMats.ferriteVein, -0.5, 0.7, -0.2));
      break;
    case 'crystal':
      for (let i = 0; i < 4; i++) {
        const c = mesh(new THREE.ConeGeometry(0.3, 1.8 + scale + i * 0.3, 5), nodeMats.crystal, (i % 2) * 0.5 - 0.25, 0.9, (i >> 1) * 0.5 - 0.25);
        c.rotation.set((i - 1.5) * 0.25, i, (i % 2 ? 1 : -1) * 0.2);
        g.add(c);
      }
      break;
  }
  return g;
}

export type CreatureKind = 'skitter' | 'brute' | 'mother' | 'queen';

export function makeCreature(kind: CreatureKind): THREE.Group {
  const g = new THREE.Group();
  const body = std({ skitter: 0x4d8a3a, brute: 0x7a3a64, mother: 0x9a5e28, queen: 0x3e2452 }[kind], { ...HIDE });
  const eye = glow(kind === 'queen' ? 0xff2244 : kind === 'mother' ? 0xff8a3d : 0xfff04a, 2);
  const s = { skitter: 0.6, brute: 1.3, mother: 2.2, queen: 3 }[kind];
  g.add(mesh(new THREE.SphereGeometry(0.7 * s, 8, 6), body, 0, 0.8 * s, 0));
  g.add(mesh(new THREE.SphereGeometry(0.45 * s, 8, 6), body, 0, 0.95 * s, 0.75 * s));
  g.add(mesh(new THREE.SphereGeometry(0.1 * s, 6, 4), eye, -0.18 * s, 1.1 * s, 1.12 * s));
  g.add(mesh(new THREE.SphereGeometry(0.1 * s, 6, 4), eye, 0.18 * s, 1.1 * s, 1.12 * s));
  for (let i = 0; i < 6; i++) {
    const side = i < 3 ? -1 : 1;
    const leg = mesh(new THREE.CylinderGeometry(0.05 * s, 0.03 * s, 1.1 * s, 4), body, side * 0.7 * s, 0.4 * s, ((i % 3) - 1) * 0.45 * s);
    leg.rotation.z = side * 0.9;
    g.add(leg);
  }
  if (kind === 'mother') {
    const sac = glow(0xffb347, 0.6);
    for (let i = 0; i < 4; i++) g.add(mesh(new THREE.SphereGeometry(0.28 * s, 6, 5), sac, ((i % 2) - 0.5) * 0.7 * s, 0.9 * s, -0.6 * s - (i >> 1) * 0.35 * s));
  }
  if (kind === 'queen') {
    for (let i = 0; i < 5; i++) {
      const spike = mesh(new THREE.ConeGeometry(0.25 * s * 0.4, 1.2 * s * 0.5, 5), glow(0xc77dff, 1), (i - 2) * 0.3 * s, 1.45 * s, -0.1 * s);
      spike.rotation.x = -0.4;
      g.add(spike);
    }
  }
  return g;
}

const pieceMats = {
  floor: std(0x9aa2b0, { roughness: 0.6, ...FLOOR_PLATE }),
  wall: std(0xb4bcc8, { roughness: 0.6, ...PANEL }),
  stripe: glow(0xff9a3c, 0.8),
  dark: std(0x5a6270, { roughness: 0.6, ...FLOOR_PLATE }),
  o2: glow(0x40d8ff, 1.5),
  screen: glow(0x52f2c6, 1.2),
};

export function makePiece(kind: PieceKind): THREE.Group {
  const g = new THREE.Group();
  switch (kind) {
    case 'floor':
      g.add(mesh(new THREE.BoxGeometry(GRID, 0.2, GRID), pieceMats.floor, 0, 0.1, 0));
      break;
    case 'wall':
      g.add(mesh(new THREE.BoxGeometry(GRID, 2.6, 0.3), pieceMats.wall, 0, 1.3, 0));
      g.add(mesh(new THREE.BoxGeometry(GRID, 0.12, 0.32), pieceMats.stripe, 0, 2.1, 0));
      break;
    case 'door': {
      const frame = pieceMats.dark;
      g.add(mesh(new THREE.BoxGeometry(0.2, WALL_HEIGHT, 0.34), frame, -GRID / 2 + 0.1, WALL_HEIGHT / 2, 0));
      g.add(mesh(new THREE.BoxGeometry(0.2, WALL_HEIGHT, 0.34), frame, GRID / 2 - 0.1, WALL_HEIGHT / 2, 0));
      g.add(mesh(new THREE.BoxGeometry(GRID, 0.3, 0.34), frame, 0, WALL_HEIGHT - 0.15, 0));
      // Hinged on the left post; Base rotates this group to open the door.
      const panel = new THREE.Group();
      panel.name = 'panel';
      panel.position.set(-GRID / 2 + 0.2, 0, 0);
      panel.add(mesh(new THREE.BoxGeometry(GRID - 0.4, WALL_HEIGHT - 0.3, 0.12), pieceMats.wall, (GRID - 0.4) / 2, (WALL_HEIGHT - 0.3) / 2, 0));
      panel.add(mesh(new THREE.BoxGeometry(0.5, 0.1, 0.14), pieceMats.stripe, (GRID - 0.4) / 2, 1.3, 0));
      g.add(panel);
      break;
    }
    case 'ramp': {
      const length = Math.hypot(GRID, WALL_HEIGHT);
      const slab = mesh(new THREE.BoxGeometry(GRID, 0.2, length), pieceMats.floor, 0, WALL_HEIGHT / 2, 0);
      // Climbs toward +z: tilt the +z end up.
      slab.rotation.x = -Math.atan2(WALL_HEIGHT, GRID);
      g.add(slab);
      for (let i = 0; i < 5; i++) g.add(mesh(new THREE.BoxGeometry(GRID, 0.06, 0.08), pieceMats.stripe, 0, 0.2 + (i + 0.5) * (WALL_HEIGHT / 5), -GRID / 2 + (i + 0.5) * (GRID / 5)));
      break;
    }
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
  }
  return g;
}

export function makeCrashPod(): THREE.Group {
  const g = new THREE.Group();
  const hull = std(0xd4d7de, { roughness: 0.5, ...HULL });
  const pod = mesh(new THREE.CapsuleGeometry(1.6, 3, 6, 12), hull, 0, 1.4, 0);
  pod.rotation.set(Math.PI / 2 - 0.35, 0, 0.3);
  g.add(pod);
  const scorch = mesh(new THREE.CircleGeometry(4.5, 16), new THREE.MeshStandardMaterial({ color: 0x1a1420, roughness: 1 }), 0, 0.03, 0);
  scorch.rotation.x = -Math.PI / 2;
  g.add(scorch);
  g.add(mesh(new THREE.BoxGeometry(1.2, 1, 1.2), pieceMats.dark, 2.8, 0.5, 1.5));
  g.add(mesh(new THREE.BoxGeometry(0.9, 0.5, 0.05), pieceMats.screen, 2.8, 1.1, 2.1));
  g.add(mesh(new THREE.CylinderGeometry(0.35, 0.35, 1.4, 8), pieceMats.o2, -2.6, 0.9, 1.4));
  return g;
}

function makeBeam(color: number): THREE.Mesh {
  const beam = new THREE.Mesh(
    new THREE.CylinderGeometry(0.6, 0.6, 220, 8, 1, true),
    new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.35, depthWrite: false }),
  );
  beam.position.y = 110;
  return beam;
}

export function makeNest(): { root: THREE.Group; beam: THREE.Mesh } {
  const g = new THREE.Group();
  const bone = std(0xd8c8a8, { ...ROCK });
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2;
    const rib = mesh(new THREE.ConeGeometry(0.35, 4 + (i % 3), 5), bone, Math.cos(a) * 7, 1.5, Math.sin(a) * 7);
    rib.rotation.set(Math.sin(a) * -0.5, 0, Math.cos(a) * 0.5);
    g.add(rib);
  }
  const floor = mesh(new THREE.CircleGeometry(7, 16), std(0x3a2a1a), 0, 0.05, 0);
  floor.rotation.x = -Math.PI / 2;
  g.add(floor);
  for (let i = 0; i < 6; i++) g.add(mesh(new THREE.SphereGeometry(0.5, 6, 5), glow(0xffb347, 0.5), Math.cos(i) * 3, 0.4, Math.sin(i * 2) * 3));
  const beam = makeBeam(0xff8a3d);
  g.add(beam);
  return { root: g, beam };
}

export function makeCache(): THREE.Group {
  const g = new THREE.Group();
  g.add(mesh(new THREE.BoxGeometry(0.8, 0.6, 0.6), std(0x2b313b, { metalness: 0.5 }), 0, 0.3, 0));
  g.add(mesh(new THREE.BoxGeometry(0.82, 0.08, 0.62), glow(0xff9a3c, 1.5), 0, 0.45, 0));
  const beam = new THREE.Mesh(
    new THREE.CylinderGeometry(0.15, 0.15, 40, 6, 1, true),
    new THREE.MeshBasicMaterial({ color: 0xff9a3c, transparent: true, opacity: 0.5, depthWrite: false }),
  );
  beam.position.y = 20;
  g.add(beam);
  return g;
}

/** Ground ring that grows to warn of an area attack. */
export function makeWarningRing(radius: number): THREE.Mesh {
  const ring = new THREE.Mesh(
    new THREE.RingGeometry(radius - 0.3, radius, 32),
    new THREE.MeshBasicMaterial({ color: 0xff3344, transparent: true, opacity: 0.7, side: THREE.DoubleSide, depthWrite: false }),
  );
  ring.rotation.x = -Math.PI / 2;
  return ring;
}

export function makeHive(): { root: THREE.Group; beam: THREE.Mesh } {
  const g = new THREE.Group();
  const shell = std(0x4a2a5c, { ...ROCK });
  g.add(mesh(new THREE.SphereGeometry(6, 10, 7, 0, Math.PI * 2, 0, Math.PI / 2), shell, 0, 0, 0));
  for (let i = 0; i < 9; i++) {
    const a = (i / 9) * Math.PI * 2;
    const spike = mesh(new THREE.ConeGeometry(0.8, 6 + (i % 3) * 2, 5), shell, Math.cos(a) * 6.5, 2.5, Math.sin(a) * 6.5);
    spike.rotation.set(Math.sin(a) * 0.4, 0, -Math.cos(a) * 0.4);
    g.add(spike);
  }
  // Beacon so the player can find it from far away.
  const beam = makeBeam(0xc77dff);
  g.add(beam);
  return { root: g, beam };
}
