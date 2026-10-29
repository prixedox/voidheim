// Creatures built in code: a body plan (crawler, hunter, strider, grazer, hopper, flyer, serpent, walker) shaped by
// a spec, skinned with our own generated textures, and moved by a procedural animator: legs swing in a gait
// matched to speed, bodies breathe, heads look about, attacks lunge, hits flinch, deaths fold up and topple.
// The animator answers the same calls the enemy code makes of any creature (loops, one-shots, death).
import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { skin, type SkinKind } from './proctex';

export type BodyPlan = 'crawler' | 'hunter' | 'strider' | 'grazer' | 'hopper' | 'flyer' | 'serpent' | 'walker';

export interface CreatureSpec {
  plan: BodyPlan;
  /** Overall height in metres; the model is built at height 1 and scaled. */
  size: number;
  skin: SkinKind;
  /** Body tint (linear sRGB hex). */
  color: number;
  /** Underside, limbs and horns. */
  accent: number;
  /** Colour of glowing eyes and spots; none for a dull creature. */
  glow?: number;
  /** Crawlers: pairs of legs (default 4). */
  legPairs?: number;
  /** Spikes along the back. */
  spines?: number;
  /** Girth, 1 = normal. */
  bulk?: number;
  /** Grazers and walkers: how far the neck reaches, 1 = normal. */
  reach?: number;
  /** Flyers: a long segmented tail instead of an insect's abdomen (wyrms). */
  serpentine?: boolean;
}

/** What the enemy code asks of a creature's motion (the rigged Animator offers the same). */
export type MotionLoop = 'idle' | 'move' | 'run' | 'idle_armed' | 'idle_gun' | 'run_back' | 'run_left' | 'run_right';
export type MotionShot = 'attack' | 'hit' | 'death' | 'roll' | 'hit_2' | 'interact' | 'shoot' | 'punch_left' | 'punch_right' | 'kick';
export interface CreatureAnimator {
  dead: boolean;
  /** The loop playing now. */
  readonly clip: MotionLoop;
  setLoop(clip: MotionLoop, speed?: number): void;
  play(clip: MotionShot, speed?: number): void;
  update(dt: number): void;
  revive(): void;
  /** Turn the head toward something `yaw` radians off the body's heading, or let it glance about (null). */
  look?(yaw: number | null): void;
  /** How fast the body is turning (radians per second, + to the left), to lean into turns. */
  turn?(rate: number): void;
}

// ---------- parts ----------

interface Leg {
  hip: THREE.Group;
  knee: THREE.Group;
  /** -1 left, 1 right. */
  side: number;
  /** 0..1 offset in the gait cycle. */
  offset: number;
  /** Spider-like legs swing about the vertical; upright legs about the side axis. */
  splayed: boolean;
  /** Resting angles. */
  restHip: THREE.Euler;
  restKnee: THREE.Euler;
}

interface Body {
  /** Everything above the feet: bobs, leans, lunges and topples. */
  body: THREE.Group;
  head: THREE.Group | null;
  jaw: THREE.Group | null;
  legs: Leg[];
  tail: THREE.Group[];
  wings: { wing: THREE.Group; side: number }[];
  /** Serpents: the chain that slithers. */
  spine: THREE.Group[];
  /** Torso pieces that breathe. */
  chest: THREE.Object3D[];
  restBodyY: number;
}

function mesh(geo: THREE.BufferGeometry, mat: THREE.Material): THREE.Mesh {
  const m = new THREE.Mesh(geo, mat);
  m.castShadow = true;
  m.receiveShadow = true;
  return m;
}

/** An ellipsoid of radii (x, y, z) at (px, py, pz). */
function blob(mat: THREE.Material, rx: number, ry: number, rz: number, px = 0, py = 0, pz = 0): THREE.Mesh {
  const m = mesh(new THREE.SphereGeometry(1, 18, 12), mat);
  m.scale.set(rx, ry, rz);
  m.position.set(px, py, pz);
  return m;
}

/** A tapered bone hanging down from its group's origin: length `len`, radius `r0` at the top and `r1` at the tip. */
function bone(mat: THREE.Material, len: number, r0: number, r1: number): THREE.Mesh {
  const geo = new THREE.CylinderGeometry(r0, r1, len, 7, 1);
  geo.translate(0, -len / 2, 0);
  return mesh(geo, mat);
}

/** A leg at `at` on `parent`: thigh `l1` and shin `l2`, with a claw at the foot. */
function leg(parent: THREE.Object3D, mats: Mats, at: THREE.Vector3, l1: number, l2: number, r: number, side: number, offset: number, splayed: boolean, hip: THREE.Euler, knee: THREE.Euler): Leg {
  const h = new THREE.Group();
  h.position.copy(at);
  h.rotation.copy(hip);
  h.rotation.order = 'YZX';
  h.add(bone(mats.skin, l1, r, r * 0.75));
  const k = new THREE.Group();
  k.position.y = -l1;
  k.rotation.copy(knee);
  k.rotation.order = 'YZX';
  k.add(bone(mats.accent, l2, r * 0.75, r * 0.3));
  const claw = mesh(new THREE.ConeGeometry(r * 0.45, r * 1.6, 5), mats.accent);
  claw.position.y = -l2 - r * 0.5;
  claw.rotation.x = Math.PI;
  k.add(claw);
  h.add(k);
  parent.add(h);
  return { hip: h, knee: k, side, offset, splayed, restHip: hip.clone(), restKnee: knee.clone() };
}

/** A head on `parent` at `at`: skull, a hinged jaw, and glowing eyes (if the creature glows). */
function head(parent: THREE.Object3D, mats: Mats, at: THREE.Vector3, size: number, snout: number): { head: THREE.Group; jaw: THREE.Group } {
  const h = new THREE.Group();
  h.position.copy(at);
  h.add(blob(mats.skin, size * 0.75, size * 0.6, size * (0.8 + snout * 0.6), 0, 0, size * snout * 0.4));
  const jaw = new THREE.Group();
  jaw.position.set(0, -size * 0.25, -size * 0.1);
  jaw.add(blob(mats.accent, size * 0.6, size * 0.22, size * (0.7 + snout * 0.5), 0, -size * 0.1, size * (0.35 + snout * 0.35)));
  h.add(jaw);
  for (const s of [-1, 1]) {
    const eye = mesh(new THREE.SphereGeometry(size * 0.16, 10, 8), mats.eye);
    eye.position.set(s * size * 0.42, size * 0.2, size * (0.55 + snout * 0.3));
    h.add(eye);
  }
  parent.add(h);
  return { head: h, jaw };
}

/** Spikes along the back from z0 to z1 at height y. */
function spines(parent: THREE.Object3D, mats: Mats, n: number, y: number, z0: number, z1: number, len: number): void {
  for (let i = 0; i < n; i++) {
    const t = n === 1 ? 0.5 : i / (n - 1);
    const spike = mesh(new THREE.ConeGeometry(len * 0.22, len * (0.6 + 0.4 * Math.sin(t * Math.PI)), 5), mats.accent);
    spike.position.set(0, y, z0 + (z1 - z0) * t);
    spike.rotation.x = -0.35;
    parent.add(spike);
  }
}

/** A chain of shrinking segments trailing back from `at` (tails, necks via negative `dir`). */
function chain(parent: THREE.Object3D, mat: THREE.Material, at: THREE.Vector3, n: number, len: number, r0: number, r1: number, pitch: number): THREE.Group[] {
  const out: THREE.Group[] = [];
  let into: THREE.Object3D = parent;
  let pos = at.clone();
  for (let i = 0; i < n; i++) {
    const g = new THREE.Group();
    g.position.copy(pos);
    g.rotation.x = i === 0 ? pitch : 0;
    const r = r0 + (r1 - r0) * (i / Math.max(1, n - 1));
    const seg = blob(mat, r, r, len * 0.6, 0, 0, -len * 0.5);
    g.add(seg);
    into.add(g);
    out.push(g);
    into = g;
    pos = new THREE.Vector3(0, 0, -len * 0.9);
  }
  return out;
}

// ---------- materials ----------

interface Mats {
  skin: THREE.MeshStandardMaterial;
  accent: THREE.MeshStandardMaterial;
  eye: THREE.Material;
  membrane: THREE.MeshStandardMaterial;
}

function materials(spec: CreatureSpec): Mats {
  const s = skin(spec.skin);
  const glow = spec.glow !== undefined ? new THREE.Color(spec.glow) : null;
  const skinMat = new THREE.MeshStandardMaterial({
    color: spec.color, map: s.map, normalMap: s.normalMap, roughness: spec.skin === 'chitin' ? 0.38 : 0.7, metalness: 0,
    ...(glow ? { emissive: glow, emissiveMap: s.glowMap, emissiveIntensity: 1.4 } : {}),
  });
  const accent = new THREE.MeshStandardMaterial({ color: spec.accent, map: s.map, normalMap: s.normalMap, roughness: 0.55 });
  const eye = glow
    ? new THREE.MeshStandardMaterial({ color: glow, emissive: glow, emissiveIntensity: 2.2, roughness: 0.2 })
    : new THREE.MeshStandardMaterial({ color: 0x0c0a10, roughness: 0.1, metalness: 0.2 });
  const membraneSkin = skin('membrane');
  const membrane = new THREE.MeshStandardMaterial({
    color: spec.accent, map: membraneSkin.map, normalMap: membraneSkin.normalMap, roughness: 0.5, transparent: true, opacity: 0.8, side: THREE.DoubleSide,
    ...(glow ? { emissive: glow, emissiveIntensity: 0.25 } : {}),
  });
  return { skin: skinMat, accent, eye, membrane };
}

// ---------- body plans (all built at height ~1, facing +z) ----------

/** Bulk widens a body only part of the way, so heavy creatures read as heavy rather than as balloons. */
function girth(spec: CreatureSpec): number {
  return 1 + ((spec.bulk ?? 1) - 1) * 0.45;
}

function crawler(spec: CreatureSpec, m: Mats): Body {
  const body = new THREE.Group();
  const bulk = girth(spec);
  const y = 0.55;
  body.position.y = y;
  const thorax = blob(m.skin, 0.42 * bulk, 0.3 * bulk, 0.45, 0, 0, 0.15);
  const abdomen = blob(m.skin, 0.62 * bulk, 0.5 * bulk, 0.75, 0, 0.12, -0.75);
  body.add(thorax, abdomen);
  const { head: h, jaw } = head(body, m, new THREE.Vector3(0, 0.02, 0.62), 0.32, 0.2);
  // Mandibles on the jaw.
  for (const s of [-1, 1]) {
    const mand = mesh(new THREE.ConeGeometry(0.06, 0.38, 5), m.accent);
    mand.position.set(s * 0.14, -0.05, 0.42);
    mand.rotation.set(Math.PI / 2, 0, s * 0.35);
    jaw.add(mand);
  }
  const pairs = spec.legPairs ?? 4;
  const legs: Leg[] = [];
  for (let i = 0; i < pairs; i++) {
    const z = 0.4 - (i / Math.max(1, pairs - 1)) * 0.75;
    for (const side of [-1, 1]) {
      // Alternating tetrapod gait: neighbours and opposite legs out of phase.
      const offset = ((i + (side > 0 ? 1 : 0)) % 2) * 0.5;
      const fan = (i / Math.max(1, pairs - 1) - 0.5) * 1.1;
      legs.push(leg(body, m, new THREE.Vector3(side * 0.3 * bulk, 0, z), 0.5, 0.7, 0.05, side, offset, true,
        new THREE.Euler(0, side * fan, side * 1.15), new THREE.Euler(0, 0, -side * 1.9)));
    }
  }
  if (spec.spines) spines(abdomen.parent as THREE.Object3D, m, spec.spines, 0.58, -0.2, -1.2, 0.35);
  return { body, head: h, jaw, legs, tail: [], wings: [], spine: [], chest: [abdomen], restBodyY: y };
}

function hunter(spec: CreatureSpec, m: Mats): Body {
  const body = new THREE.Group();
  const bulk = girth(spec);
  const y = 0.62;
  body.position.y = y;
  const chest = blob(m.skin, 0.28 * bulk, 0.3 * bulk, 0.42, 0, 0.05, 0.2);
  const hips = blob(m.skin, 0.24 * bulk, 0.24 * bulk, 0.38, 0, 0.02, -0.35);
  const belly = blob(m.accent, 0.2 * bulk, 0.16 * bulk, 0.5, 0, -0.14, -0.05);
  body.add(chest, hips, belly);
  const neck = chain(body, m.skin, new THREE.Vector3(0, 0.12, 0.5), 1, 0.3, 0.16 * bulk, 0.14, -0.6);
  const { head: h, jaw } = head(neck[0], m, new THREE.Vector3(0, 0.02, 0.18), 0.22, 0.9);
  h.rotation.x = 0.55;
  const legs: Leg[] = [];
  for (const [z, front] of [[0.3, true], [-0.4, false]] as [number, boolean][]) {
    for (const side of [-1, 1]) {
      // Trot: diagonal pairs move together.
      const offset = (front === (side > 0) ? 0 : 0.5);
      legs.push(leg(body, m, new THREE.Vector3(side * 0.17 * bulk, -0.05, z), 0.32, 0.33, 0.06 * bulk, side, offset, false,
        new THREE.Euler(front ? 0.15 : -0.35, 0, 0), new THREE.Euler(front ? -0.35 : 0.6, 0, 0)));
    }
  }
  const tail = chain(body, m.skin, new THREE.Vector3(0, 0.08, -0.65), 4, 0.22, 0.09, 0.03, 0.4);
  if (spec.spines) spines(body, m, spec.spines, 0.32, 0.4, -0.5, 0.22);
  return { body, head: h, jaw, legs, tail, wings: [], spine: [], chest: [chest], restBodyY: y };
}

function strider(spec: CreatureSpec, m: Mats): Body {
  const body = new THREE.Group();
  const bulk = girth(spec);
  const y = 0.55;
  body.position.y = y;
  const torso = blob(m.skin, 0.2 * bulk, 0.24 * bulk, 0.42, 0, 0.12, 0.05);
  torso.rotation.x = -0.35;
  body.add(torso, blob(m.accent, 0.14 * bulk, 0.14 * bulk, 0.3, 0, 0.0, 0.1));
  const neck = chain(body, m.skin, new THREE.Vector3(0, 0.32, 0.32), 2, 0.18, 0.1 * bulk, 0.08, -0.9);
  const { head: h, jaw } = head(neck[1], m, new THREE.Vector3(0, 0, 0.12), 0.18, 1.1);
  h.rotation.x = 1.1;
  const legs: Leg[] = [];
  for (const side of [-1, 1]) {
    legs.push(leg(body, m, new THREE.Vector3(side * 0.12 * bulk, 0, -0.08), 0.3, 0.32, 0.06 * bulk, side, side > 0 ? 0 : 0.5, false,
      new THREE.Euler(-0.5, 0, 0), new THREE.Euler(0.95, 0, 0)));
    // Small clawed arms.
    const arm = new THREE.Group();
    arm.position.set(side * 0.13, 0.22, 0.3);
    arm.rotation.x = 0.9;
    arm.add(bone(m.accent, 0.18, 0.025, 0.012));
    body.add(arm);
  }
  const tail = chain(body, m.skin, new THREE.Vector3(0, 0.12, -0.32), 5, 0.24, 0.1 * bulk, 0.025, 0.25);
  if (spec.spines) spines(body, m, spec.spines, 0.3, 0.2, -0.45, 0.18);
  return { body, head: h, jaw, legs, tail, wings: [], spine: [], chest: [torso], restBodyY: y };
}

function grazer(spec: CreatureSpec, m: Mats): Body {
  const body = new THREE.Group();
  const bulk = girth(spec);
  const reach = spec.reach ?? 1;
  const y = 0.55;
  body.position.y = y;
  const barrel = blob(m.skin, 0.3 * bulk, 0.26 * bulk, 0.55, 0, 0.05, 0);
  body.add(barrel, blob(m.accent, 0.24 * bulk, 0.14, 0.45, 0, -0.14, 0));
  const neck = chain(body, m.skin, new THREE.Vector3(0, 0.15, 0.45), 4, 0.2 * reach, 0.13 * bulk, 0.07, -0.9);
  for (const n of neck.slice(1)) n.rotation.x = 0.18;
  const { head: h, jaw } = head(neck[3], m, new THREE.Vector3(0, 0, 0.08), 0.13, 0.7);
  h.rotation.x = 0.7;
  const legs: Leg[] = [];
  for (const [z, front] of [[0.32, true], [-0.32, false]] as [number, boolean][]) {
    for (const side of [-1, 1]) {
      // A walking grazer's legs go round one after another.
      const offset = (front ? 0 : 0.5) + (side > 0 ? 0.25 : 0);
      legs.push(leg(body, m, new THREE.Vector3(side * 0.2 * bulk, -0.08, z), 0.25, 0.25, 0.07 * bulk, side, offset, false,
        new THREE.Euler(0, 0, 0), new THREE.Euler(0, 0, 0)));
    }
  }
  const tail = chain(body, m.skin, new THREE.Vector3(0, 0.05, -0.55), 3, 0.18, 0.07, 0.02, 0.6);
  if (spec.spines) spines(body, m, spec.spines, 0.3, 0.35, -0.45, 0.25);
  return { body, head: h, jaw, legs, tail, wings: [], spine: [], chest: [barrel], restBodyY: y };
}

function hopper(spec: CreatureSpec, m: Mats): Body {
  const body = new THREE.Group();
  const bulk = girth(spec);
  const y = 0.42;
  body.position.y = y;
  const sac = blob(m.skin, 0.5 * bulk, 0.42 * bulk, 0.5 * bulk, 0, 0, -0.05);
  body.add(sac, blob(m.accent, 0.4 * bulk, 0.25 * bulk, 0.42 * bulk, 0, -0.18, 0));
  const { head: h, jaw } = head(body, m, new THREE.Vector3(0, 0.12, 0.42 * bulk), 0.3, 0.1);
  const legs: Leg[] = [];
  for (const side of [-1, 1]) {
    // Big folded hind legs push together; small forelegs paddle.
    legs.push(leg(body, m, new THREE.Vector3(side * 0.38 * bulk, -0.05, -0.2), 0.32, 0.36, 0.07, side, 0, false,
      new THREE.Euler(-1.1, 0, side * 0.3), new THREE.Euler(2.0, 0, 0)));
    legs.push(leg(body, m, new THREE.Vector3(side * 0.26 * bulk, -0.15, 0.3), 0.16, 0.16, 0.04, side, 0.5, false,
      new THREE.Euler(0.4, 0, side * 0.2), new THREE.Euler(-0.5, 0, 0)));
  }
  if (spec.spines) spines(body, m, spec.spines, 0.42 * bulk, 0.2, -0.4, 0.2);
  return { body, head: h, jaw, legs, tail: [], wings: [], spine: [], chest: [sac], restBodyY: y };
}

function flyer(spec: CreatureSpec, m: Mats): Body {
  const body = new THREE.Group();
  const bulk = girth(spec);
  const y = 0.6;
  body.position.y = y;
  const thorax = blob(m.skin, 0.2 * bulk, 0.18 * bulk, 0.26, 0, 0, 0.05);
  const abdomen = blob(m.skin, 0.2 * bulk, 0.2 * bulk, spec.serpentine ? 0.3 : 0.45, 0, -0.08, spec.serpentine ? -0.3 : -0.5);
  abdomen.rotation.x = spec.serpentine ? 0 : 0.3;
  body.add(thorax, abdomen);
  const tail = spec.serpentine ? chain(body, m.skin, new THREE.Vector3(0, -0.05, -0.55), 7, 0.22, 0.15 * bulk, 0.03, 0.05) : [];
  if (spec.spines && spec.serpentine) spines(body, m, spec.spines, 0.2 * bulk, 0.2, -0.5, 0.18);
  const { head: h, jaw } = head(body, m, new THREE.Vector3(0, 0.02, 0.32), 0.16, 0.2);
  const wings: { wing: THREE.Group; side: number }[] = [];
  for (const side of [-1, 1]) {
    for (const [z, span] of [[0.12, 1.0], [-0.08, 0.75]]) {
      const wing = new THREE.Group();
      wing.position.set(side * 0.12, 0.12, z);
      const shape = new THREE.Shape();
      shape.moveTo(0, 0);
      shape.quadraticCurveTo(span * 0.5, 0.3, span, 0.05);
      shape.quadraticCurveTo(span * 0.6, -0.25, 0, -0.12);
      const geo = new THREE.ShapeGeometry(shape, 8);
      geo.rotateX(-Math.PI / 2);
      if (side < 0) geo.scale(-1, 1, 1);
      const w = mesh(geo, m.membrane);
      w.castShadow = false;
      wing.add(w);
      body.add(wing);
      wings.push({ wing, side });
    }
  }
  const legs: Leg[] = [];
  for (let i = 0; i < 3; i++) {
    for (const side of [-1, 1]) {
      legs.push(leg(body, m, new THREE.Vector3(side * 0.1, -0.12, 0.15 - i * 0.12), 0.18, 0.22, 0.02, side, i * 0.33, false,
        new THREE.Euler(0.5, 0, side * 0.4), new THREE.Euler(-0.9, 0, 0)));
    }
  }
  if (!spec.serpentine) {
    // An insect's stinger at the tip.
    const sting = mesh(new THREE.ConeGeometry(0.05, 0.25, 5), m.accent);
    sting.position.set(0, -0.2, -0.95);
    sting.rotation.x = -Math.PI / 2 - 0.4;
    body.add(sting);
  }
  return { body, head: h, jaw, legs: spec.serpentine ? legs.slice(0, 4) : legs, tail, wings, spine: [], chest: [abdomen], restBodyY: y };
}

function serpent(spec: CreatureSpec, m: Mats): Body {
  const body = new THREE.Group();
  const bulk = girth(spec);
  const y = 0.12;
  body.position.y = y;
  const segs = chain(body, m.skin, new THREE.Vector3(0, 0, 0.6), 10, 0.22, 0.12 * bulk, 0.03, 0);
  const { head: h, jaw } = head(body, m, new THREE.Vector3(0, 0.04, 0.72), 0.17, 0.6);
  if (spec.spines) spines(body, m, spec.spines, 0.1, 0.5, -0.6, 0.12);
  return { body, head: h, jaw, legs: [], tail: [], wings: [], spine: segs, chest: [segs[0]], restBodyY: y };
}

function walker(spec: CreatureSpec, m: Mats): Body {
  const body = new THREE.Group();
  const bulk = girth(spec);
  const y = 0.5;
  body.position.y = y;
  // Hunched: a long torso leaning forward, a low-slung head, arms that nearly reach the ground.
  const torso = blob(m.skin, 0.17 * bulk, 0.26, 0.13 * bulk, 0, 0.25, 0.04);
  torso.rotation.x = 0.35;
  const pelvis = blob(m.accent, 0.13 * bulk, 0.09, 0.1 * bulk, 0, 0.02, 0);
  body.add(torso, pelvis);
  const { head: h, jaw } = head(body, m, new THREE.Vector3(0, 0.5, 0.16), 0.12, 0.35 * (spec.reach ?? 1));
  const legs: Leg[] = [];
  for (const side of [-1, 1]) {
    legs.push(leg(body, m, new THREE.Vector3(side * 0.09 * bulk, -0.02, 0), 0.25, 0.26, 0.045 * bulk, side, side > 0 ? 0 : 0.5, false,
      new THREE.Euler(-0.15, 0, 0), new THREE.Euler(0.25, 0, 0)));
    // Arms swing opposite their own side's leg.
    legs.push(leg(body, m, new THREE.Vector3(side * 0.2 * bulk, 0.42, 0.1), 0.24, 0.26, 0.035 * bulk, side, side > 0 ? 0.5 : 0, false,
      new THREE.Euler(0.2, 0, side * 0.15), new THREE.Euler(-0.4, 0, 0)));
  }
  if (spec.spines) spines(body, m, spec.spines, 0.42, 0.1, -0.1, 0.12);
  return { body, head: h, jaw, legs, tail: [], wings: [], spine: [], chest: [torso], restBodyY: y };
}

const PLANS: Record<BodyPlan, (spec: CreatureSpec, m: Mats) => Body> = { crawler, hunter, strider, grazer, hopper, flyer, serpent, walker };

// ---------- motion ----------

/** Seconds each one-shot takes at speed 1. */
const SHOT_SECONDS: Record<MotionShot, number> = {
  attack: 0.55, hit: 0.3, death: 1.4, roll: 0.5, hit_2: 0.3, interact: 0.5, shoot: 0.4, punch_left: 0.4, punch_right: 0.4, kick: 0.5,
};

/** How far a head turns to follow something (radians either way). */
const MAX_LOOK = 0.9;

class ProceduralAnimator implements CreatureAnimator {
  dead = false;
  private loop: MotionLoop = 'idle';
  private loopSpeed = 1;
  /** 0 standing … 1 at a run, eased so changes of pace blend. */
  private gait = 0;
  private phase = Math.random();
  private time = Math.random() * 10;
  private shot: { clip: MotionShot; t: number; seconds: number } | null = null;
  private deathT = 0;
  private lookAt: number | null = null;
  /** 0 glancing about … 1 fixed on what it's looking at, eased. */
  private attention = 0;
  private lookYaw = 0;

  constructor(private readonly plan: BodyPlan, private readonly b: Body) {}

  get clip(): MotionLoop {
    return this.loop;
  }

  setLoop(clip: MotionLoop, speed = 1): void {
    this.loop = clip;
    this.loopSpeed = speed;
  }

  look(yaw: number | null): void {
    this.lookAt = yaw === null ? null : Math.max(-MAX_LOOK, Math.min(MAX_LOOK, yaw));
  }

  play(clip: MotionShot, speed = 1): void {
    if (this.dead) return;
    if (clip === 'death') this.dead = true;
    this.shot = { clip, t: 0, seconds: SHOT_SECONDS[clip] / Math.max(0.2, speed) };
  }

  revive(): void {
    this.dead = false;
    this.shot = null;
    this.deathT = 0;
  }

  update(dt: number): void {
    this.time += dt;
    this.attention += ((this.lookAt === null ? 0 : 1) - this.attention) * Math.min(1, dt * 4);
    if (this.lookAt !== null) this.lookYaw += (this.lookAt - this.lookYaw) * Math.min(1, dt * 6);
    const target = this.loop === 'run' ? 1 : this.loop === 'idle' || this.loop === 'idle_armed' || this.loop === 'idle_gun' ? 0 : 0.55;
    this.gait += (target - this.gait) * Math.min(1, dt * 6);
    // Steps per second rise with pace; a running creature also takes longer strides (larger swing below).
    this.phase = (this.phase + dt * (0.9 + 1.6 * this.gait) * this.loopSpeed) % 1;
    let attack = 0;
    let hit = 0;
    if (this.shot) {
      this.shot.t += dt;
      const k = Math.min(1, this.shot.t / this.shot.seconds);
      if (this.shot.clip === 'death') this.deathT = k;
      else if (this.shot.clip === 'hit' || this.shot.clip === 'hit_2') hit = Math.sin(k * Math.PI);
      else attack = k < 0.35 ? -0.4 * (k / 0.35) : Math.sin(((k - 0.35) / 0.65) * Math.PI);
      if (k >= 1 && this.shot.clip !== 'death') this.shot = null;
    }
    this.pose(attack, hit);
  }

  private pose(attack: number, hit: number): void {
    const b = this.b;
    const t = this.time;
    const g = this.gait;
    const cycle = this.phase * Math.PI * 2;
    const breath = Math.sin(t * 1.6);
    const death = this.deathT;
    const flyer = this.plan === 'flyer';
    const hop = this.plan === 'hopper';

    // Body: bob with each step (twice per cycle), breathe, lean into a lunge, flinch back from a hit.
    const bob = hop ? Math.max(0, Math.sin(cycle)) * 0.22 * g : Math.abs(Math.sin(cycle)) * 0.035 * g;
    const hover = flyer ? Math.sin(t * 2.2) * 0.05 : 0;
    b.body.position.y = b.restBodyY + bob + hover - death * b.restBodyY * 0.85;
    b.body.position.z = attack * 0.18 - hit * 0.08;
    b.body.rotation.x = attack * 0.25 - hit * 0.3 + (hop ? -Math.sin(cycle) * 0.15 * g : 0);
    b.body.rotation.z = death * (this.plan === 'crawler' ? Math.PI * 0.9 : 1.45);
    for (const c of b.chest) {
      const base = (c.userData.baseY ??= c.scale.y) as number;
      c.scale.y = base * (1 + breath * 0.035);
    }

    // Head: an idle glance around, down into a bite; the jaw opens on the bite and gasps on a hit.
    if (b.head) {
      const glance = Math.sin(t * 0.45) * 0.35 * (1 - g);
      b.head.rotation.y = (glance * (1 - this.attention) + this.lookYaw * this.attention) * (1 - death);
      b.head.userData.baseX ??= b.head.rotation.x;
      b.head.rotation.x = (b.head.userData.baseX as number) + attack * 0.35 + Math.sin(t * 0.7) * 0.05;
    }
    if (b.jaw) b.jaw.rotation.x = Math.max(0, attack) * 0.7 + hit * 0.4 + death * 0.5 + (breath + 1) * 0.02;

    // Legs: swing through the cycle; the swing half lifts the foot. Dead legs curl in.
    for (const l of b.legs) {
      const c = cycle + l.offset * Math.PI * 2;
      const swing = Math.sin(c) * (0.25 + 0.3 * g) * g;
      const lift = Math.max(0, Math.cos(c)) * (0.5 + 0.4 * g) * g;
      if (l.splayed) {
        l.hip.rotation.set(l.restHip.x, l.restHip.y + swing, l.restHip.z + l.side * (lift * 0.35 - death * 0.9));
        l.knee.rotation.set(l.restKnee.x, l.restKnee.y, l.restKnee.z + l.side * (-lift * 0.25 + death * 0.9));
      } else {
        const tuck = flyer ? Math.sin(t * 3 + l.offset * 6) * 0.15 : 0;
        l.hip.rotation.set(l.restHip.x + swing + tuck - death * 0.6, l.restHip.y, l.restHip.z);
        l.knee.rotation.set(l.restKnee.x + lift + death * 1.1, l.restKnee.y, l.restKnee.z);
      }
    }

    // Tails sway, more at a run; serpents slither along their whole length.
    b.tail.forEach((s, i) => {
      s.rotation.y = Math.sin(t * 2 + cycle * 0.5 - i * 0.7) * (0.12 + 0.2 * g) * (1 - death);
    });
    b.spine.forEach((s, i) => {
      s.rotation.y = Math.sin(t * (1.5 + 3 * g) - i * 0.8) * (0.18 + 0.15 * g) * (1 - death);
    });

    // Wings beat fast; a dying flyer's wings fold.
    for (const { wing, side } of b.wings) {
      wing.rotation.z = side * (Math.sin(t * 28) * 0.7 * (1 - death) + death * 1.2);
    }
  }
}

/** Build a creature: its scene object (feet at y 0, facing +z) and its animator. */
export function buildCreature(spec: CreatureSpec): { obj: THREE.Group; animator: CreatureAnimator } {
  const mats = materials(spec);
  const body = PLANS[spec.plan](spec, mats);
  const model = new THREE.Group();
  model.add(body.body);
  model.scale.setScalar(spec.size);
  const obj = new THREE.Group();
  obj.add(model);
  skinRigid(obj);
  const animator = new ProceduralAnimator(spec.plan, body);
  animator.update(0);
  return { obj, animator };
}

/**
 * Draw a whole creature as one skinned mesh per material. Every part mesh stays in the hierarchy as a hidden
 * bone, so the animator moves joints and breathing pieces as before, and the GPU moves the vertices: a creature
 * costs a draw call per material instead of one per part.
 */
function skinRigid(root: THREE.Group): void {
  root.updateMatrixWorld(true);
  const parts: THREE.Mesh[] = [];
  root.traverse((o) => {
    if (o instanceof THREE.Mesh && !Array.isArray(o.material)) parts.push(o);
  });
  const byMaterial = new Map<THREE.Material, THREE.Mesh[]>();
  for (const p of parts) {
    const list = byMaterial.get(p.material as THREE.Material);
    if (list) list.push(p);
    else byMaterial.set(p.material as THREE.Material, [p]);
  }
  // Bones are the parts themselves; skinning reads only their world matrices.
  const bones = parts as unknown as THREE.Bone[];
  const skeleton = new THREE.Skeleton(bones, parts.map((p) => p.matrixWorld.clone().invert()));
  for (const [material, meshes] of byMaterial) {
    // Only attributes every part has survive the merge, and all parts must agree on being indexed.
    const names = Object.keys(meshes[0].geometry.attributes).filter((n) => meshes.every((m) => n in m.geometry.attributes));
    const geometries = meshes.map((m) => {
      const g = m.geometry.index ? m.geometry.toNonIndexed() : m.geometry.clone();
      for (const n of Object.keys(g.attributes)) if (!names.includes(n)) g.deleteAttribute(n);
      g.applyMatrix4(m.matrixWorld);
      const count = g.attributes.position.count;
      const bone = parts.indexOf(m);
      g.setAttribute('skinIndex', new THREE.Uint16BufferAttribute(new Uint16Array(count * 4).map((_, i) => (i % 4 === 0 ? bone : 0)), 4));
      g.setAttribute('skinWeight', new THREE.Float32BufferAttribute(new Float32Array(count * 4).map((_, i) => (i % 4 === 0 ? 1 : 0)), 4));
      return g;
    });
    const merged = mergeGeometries(geometries);
    if (!merged) throw new Error(`Skinning ${meshes.length} creature parts failed (attributes ${names.join(', ')})`);
    const skinned = new THREE.SkinnedMesh(merged, material);
    skinned.castShadow = true;
    skinned.receiveShadow = true;
    root.add(skinned);
    skinned.bind(skeleton, new THREE.Matrix4());
  }
  for (const p of parts) p.visible = false;
}
