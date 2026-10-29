// The pilot, built in code: a suited figure on a skeleton of named joints (the names the pose layer in pose.ts
// expects), and a procedural animator that walks, runs, strafes, stands armed or aiming, swings, shoots, punches,
// kicks, rolls, reaches, flinches and falls. One-shot moves blend in and out over the current loop.
import * as THREE from 'three';
import { HIDE, PANEL, STEEL } from './textures';
import { P } from './palette';
import type { CreatureAnimator, MotionLoop, MotionShot } from './creaturekit';

export interface PilotParts {
  root: THREE.Group;
  /** Right hand: weapons and tools; +y points along what is held. */
  tool: THREE.Group;
  /** Left hand: shields. */
  offhand: THREE.Group;
  /** Suit materials tinted by the armour worn on head, chest and legs; `userData.base` keeps the bare colour. */
  helmet: THREE.MeshStandardMaterial;
  torso: THREE.MeshStandardMaterial;
  legs: THREE.MeshStandardMaterial;
  cloak: THREE.Mesh;
  animator: CreatureAnimator;
}

type Joint = 'Body' | 'Abdomen' | 'Torso' | 'Head' | 'UpperLegL' | 'UpperLegR' | 'LowerLegL' | 'LowerLegR' | 'ShoulderL' | 'ShoulderR' | 'ElbowL' | 'ElbowR';
const JOINTS: Joint[] = ['Body', 'Abdomen', 'Torso', 'Head', 'UpperLegL', 'UpperLegR', 'LowerLegL', 'LowerLegR', 'ShoulderL', 'ShoulderR', 'ElbowL', 'ElbowR'];

/** A pose: rotation (x, y, z) per joint, plus how far the hips drop and the whole body's pitch and roll. */
interface Pose {
  rot: Record<Joint, [number, number, number]>;
  drop: number;
  pitch: number;
  roll: number;
}

function blankPose(): Pose {
  return { rot: Object.fromEntries(JOINTS.map((j) => [j, [0, 0, 0]])) as Pose['rot'], drop: 0, pitch: 0, roll: 0 };
}

function mixPose(a: Pose, b: Pose, t: number): Pose {
  const out = blankPose();
  for (const j of JOINTS) for (let k = 0; k < 3; k++) out.rot[j][k] = a.rot[j][k] + (b.rot[j][k] - a.rot[j][k]) * t;
  out.drop = a.drop + (b.drop - a.drop) * t;
  out.pitch = a.pitch + (b.pitch - a.pitch) * t;
  out.roll = a.roll + (b.roll - a.roll) * t;
  return out;
}

// ---------- the body ----------

const HIP_HEIGHT = 0.96;
const THIGH = 0.42;
const SHIN = 0.42;
const UPPER_ARM = 0.29;
const FOREARM = 0.27;

function mesh(geo: THREE.BufferGeometry, mat: THREE.Material, x = 0, y = 0, z = 0): THREE.Mesh {
  const m = new THREE.Mesh(geo, mat);
  m.position.set(x, y, z);
  m.castShadow = true;
  m.receiveShadow = true;
  return m;
}

/** A capsule limb segment hanging down `len` from its joint. */
function limb(mat: THREE.Material, len: number, r: number): THREE.Mesh {
  const geo = new THREE.CapsuleGeometry(r, len - r * 2, 4, 10);
  geo.translate(0, -len / 2, 0);
  return mesh(geo, mat);
}

function suitMaterial(color: number, surface: typeof PANEL, rough: number): THREE.MeshStandardMaterial {
  const m = new THREE.MeshStandardMaterial({ color, map: surface.map, normalMap: surface.normalMap, roughness: rough, metalness: 0.1 });
  m.userData.base = m.color.clone();
  return m;
}

export function makePilot(): PilotParts {
  const helmet = suitMaterial(0xe8ecf0, PANEL, 0.35);
  const torso = suitMaterial(0xdfe3e8, PANEL, 0.5);
  const legs = suitMaterial(0x5a6070, HIDE, 0.75);
  const accent = new THREE.MeshStandardMaterial({ color: P.signal, roughness: 0.5 });
  const dark = new THREE.MeshStandardMaterial({ color: 0x2a2e36, map: STEEL.map, normalMap: STEEL.normalMap, roughness: 0.45, metalness: 0.6 });
  const visor = new THREE.MeshStandardMaterial({ color: 0x103a40, emissive: P.mint, emissiveIntensity: 0.6, roughness: 0.05, metalness: 0.3 });
  const lights = new THREE.MeshStandardMaterial({ color: P.mint, emissive: P.mint, emissiveIntensity: 2 });

  const j = {} as Record<Joint, THREE.Bone>;
  const bone = (name: Joint, parent: THREE.Object3D, x: number, y: number, z: number): THREE.Bone => {
    const b = new THREE.Bone();
    b.name = name;
    b.position.set(x, y, z);
    parent.add(b);
    j[name] = b;
    return b;
  };
  const root = new THREE.Group();
  const body = bone('Body', root, 0, HIP_HEIGHT, 0);
  body.add(mesh(new THREE.SphereGeometry(0.15, 14, 10).scale(1.15, 0.8, 0.9), legs, 0, 0.02, 0));
  body.add(mesh(new THREE.TorusGeometry(0.15, 0.03, 6, 18).rotateX(Math.PI / 2), dark, 0, 0.08, 0));

  for (const [side, s] of [['L', 1], ['R', -1]] as const) {
    const thigh = bone(`UpperLeg${side}`, body, s * 0.1, -0.02, 0);
    thigh.add(limb(legs, THIGH, 0.075));
    thigh.add(mesh(new THREE.SphereGeometry(0.07, 10, 8), torso, 0, -THIGH, 0.03));
    const shin = bone(`LowerLeg${side}`, thigh, 0, -THIGH, 0);
    shin.add(limb(legs, SHIN, 0.065));
    // Armoured boot, toe forward.
    shin.add(mesh(new THREE.BoxGeometry(0.13, 0.11, 0.26), dark, 0, -SHIN - 0.02, 0.05));
    shin.add(mesh(new THREE.BoxGeometry(0.12, 0.05, 0.08), accent, 0, -SHIN + 0.07, 0.09));
  }

  const abdomen = bone('Abdomen', body, 0, 0.1, 0);
  abdomen.add(mesh(new THREE.CylinderGeometry(0.13, 0.14, 0.18, 12), legs, 0, 0.08, 0));
  const chest = bone('Torso', abdomen, 0, 0.18, 0);
  chest.add(mesh(new THREE.SphereGeometry(0.2, 16, 12).scale(1.1, 1.1, 0.8), torso, 0, 0.16, 0.01));
  chest.add(mesh(new THREE.BoxGeometry(0.2, 0.12, 0.04), accent, 0, 0.2, 0.15));
  // Life-support pack on the back, with tank lights.
  chest.add(mesh(new THREE.BoxGeometry(0.32, 0.4, 0.16), dark, 0, 0.16, -0.2));
  for (const x of [-0.09, 0.09]) chest.add(mesh(new THREE.CylinderGeometry(0.05, 0.05, 0.34, 10), torso, x, 0.16, -0.3));
  chest.add(mesh(new THREE.BoxGeometry(0.22, 0.03, 0.02), lights, 0, 0.3, -0.29));

  const head = bone('Head', chest, 0, 0.36, 0);
  head.add(mesh(new THREE.SphereGeometry(0.15, 18, 14), helmet, 0, 0.06, 0));
  head.add(mesh(new THREE.SphereGeometry(0.135, 18, 12, -Math.PI * 0.42, Math.PI * 0.84, Math.PI * 0.28, Math.PI * 0.36), visor, 0, 0.06, 0.025));
  head.add(mesh(new THREE.CylinderGeometry(0.012, 0.012, 0.16, 5), dark, 0.11, 0.18, -0.05));

  let tool!: THREE.Group;
  let offhand!: THREE.Group;
  for (const [side, s] of [['L', 1], ['R', -1]] as const) {
    const shoulder = bone(`Shoulder${side}`, chest, s * 0.25, 0.26, 0);
    shoulder.add(mesh(new THREE.SphereGeometry(0.085, 12, 10), torso, 0, 0, 0));
    shoulder.add(limb(torso, UPPER_ARM, 0.055));
    const elbow = bone(`Elbow${side}`, shoulder, 0, -UPPER_ARM, 0);
    elbow.add(limb(legs, FOREARM, 0.05));
    elbow.add(mesh(new THREE.SphereGeometry(0.055, 10, 8), dark, 0, -FOREARM - 0.03, 0));
    // The socket turns what is held from pointing down the arm to pointing ahead, slightly raised.
    const socket = new THREE.Group();
    socket.position.y = -FOREARM - 0.04;
    socket.rotation.x = Math.PI / 2 - 0.25;
    elbow.add(socket);
    if (side === 'R') tool = socket;
    else offhand = socket;
  }

  const cloak = mesh(new THREE.BoxGeometry(0.5, 0.9, 0.04), new THREE.MeshStandardMaterial({ color: P.ice, map: HIDE.map, normalMap: HIDE.normalMap, roughness: 0.8 }), 0, -0.25, -0.3);
  cloak.rotation.x = 0.12;
  cloak.visible = false;
  chest.add(cloak);

  root.scale.setScalar(1);
  return { root, tool, offhand, helmet, torso, legs, cloak, animator: new PilotAnimator(j) };
}

// ---------- motion ----------

/** Seconds each one-shot takes at speed 1. */
const SHOT_SECONDS: Record<MotionShot, number> = {
  attack: 0.6, hit: 0.35, hit_2: 0.35, death: 1.2, roll: 0.55, interact: 0.6, shoot: 0.35, punch_left: 0.35, punch_right: 0.35, kick: 0.55,
};

class PilotAnimator implements CreatureAnimator {
  dead = false;
  private loop: MotionLoop = 'idle';
  private speed = 1;
  private gait = 0;
  private phase = 0;
  private time = 0;
  /** Turning rate, eased (radians per second). */
  private turning = 0;
  private shot: { clip: MotionShot; t: number; seconds: number } | null = null;
  private deathT = 0;

  constructor(private readonly j: Record<Joint, THREE.Bone>) {}

  get clip(): MotionLoop {
    return this.loop;
  }

  turn(rate: number): void {
    this.turning += (rate - this.turning) * 0.15;
  }

  setLoop(clip: MotionLoop, speed = 1): void {
    this.loop = clip;
    this.speed = speed;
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
    const moving = !['idle', 'idle_armed', 'idle_gun'].includes(this.loop);
    const target = this.loop === 'run' ? 1 : moving ? 0.6 : 0;
    this.gait += (target - this.gait) * Math.min(1, dt * 8);
    this.phase = (this.phase + dt * (0.85 + 0.75 * this.gait) * Math.max(0.6, this.speed)) % 1;
    let pose = this.loopPose();
    if (this.shot) {
      this.shot.t += dt;
      const k = Math.min(1, this.shot.t / this.shot.seconds);
      // Ease in over the first fifth and out over the last, except death, which holds.
      const w = this.shot.clip === 'death' ? Math.min(1, k * 3) : Math.min(1, k * 5, (1 - k) * 5);
      if (this.shot.clip === 'death') this.deathT = k;
      pose = mixPose(pose, this.shotPose(this.shot.clip, k, pose), w);
      if (k >= 1 && this.shot.clip !== 'death') this.shot = null;
    }
    this.apply(pose);
  }

  private loopPose(): Pose {
    const p = blankPose();
    const g = this.gait;
    const c = this.phase * Math.PI * 2;
    const breath = Math.sin(this.time * 1.7);
    // Walking and running: legs swing, knees fold as each leg passes under, arms counter-swing.
    const stride = 0.35 + 0.35 * g;
    const dir = this.loop === 'run_back' ? -1 : 1;
    const sideways = this.loop === 'run_left' ? 1 : this.loop === 'run_right' ? -1 : 0;
    for (const [side, s] of [['L', 0], ['R', Math.PI]] as const) {
      const leg = Math.sin(c + s) * stride * g;
      const knee = (0.1 + 0.9 * Math.max(0, Math.cos(c + s))) * g * (0.7 + 0.5 * g);
      p.rot[`UpperLeg${side}`] = sideways ? [-Math.abs(leg) * 0.4, 0, leg * 0.8 * sideways] : [-leg * dir, 0, 0];
      p.rot[`LowerLeg${side}`] = [knee, 0, 0];
      const arm = -Math.sin(c + s) * stride * 0.8 * g;
      p.rot[`Shoulder${side}`] = [arm * dir, 0, (side === 'L' ? 1 : -1) * (0.08 + 0.04 * breath * (1 - g))];
      p.rot[`Elbow${side}`] = [-(0.2 + 0.9 * g), 0, 0];
    }
    p.drop = 0.03 * g - Math.abs(Math.sin(c)) * 0.035 * g;
    p.rot.Torso = [0.06 * g + 0.15 * g * g + breath * 0.015 * (1 - g), Math.sin(c) * 0.12 * g, 0];
    p.rot.Abdomen = [0, -Math.sin(c) * 0.06 * g, 0];
    // Standing: a slow weight shift, and the head looks about now and then; moving, you lean into turns.
    p.roll = Math.sin(this.time * 0.6) * 0.015 * (1 - g) - Math.max(-0.22, Math.min(0.22, this.turning * 0.06)) * g;
    const glance = (Math.sin(this.time * 0.23) + Math.sin(this.time * 0.37 + 1.3)) * 0.35;
    p.rot.Head = [Math.sin(this.time * 0.31) * 0.05 * (1 - g), glance * (1 - g), 0];
    if (this.loop === 'idle_armed') {
      p.rot.ShoulderR = [-0.45, 0, -0.15];
      p.rot.ElbowR = [-0.9, 0, 0];
    }
    if (this.loop === 'idle_gun') {
      p.rot.ShoulderR = [-1.35, 0.1, -0.05];
      p.rot.ElbowR = [-0.1, 0, 0];
      p.rot.ShoulderL = [-1.2, -0.45, 0.1];
      p.rot.ElbowL = [-0.5, 0, 0];
    }
    return p;
  }

  /** Where a one-shot move puts the body at `k` (0..1) through it, starting from the loop's pose. */
  private shotPose(clip: MotionShot, k: number, from: Pose): Pose {
    const p = mixPose(from, from, 0);
    const swing = (a: number, b: number) => a + (b - a) * (k < 0.3 ? 0 : Math.min(1, (k - 0.3) / 0.35));
    switch (clip) {
      case 'attack':
        // Wind up over the shoulder, then cut down and across.
        p.rot.ShoulderR = [swing(-2.6, -0.3), swing(0.3, -0.5), swing(-0.4, 0.2)];
        p.rot.ElbowR = [swing(-1.2, -0.2), 0, 0];
        p.rot.Torso = [0.15, swing(0.5, -0.45), 0];
        p.rot.Abdomen = [0, swing(0.2, -0.2), 0];
        break;
      case 'shoot':
        p.rot.ShoulderR = [-1.45 + (k < 0.25 ? -0.25 * (k / 0.25) : -0.25 * (1 - k)), 0.1, 0];
        p.rot.ElbowR = [-0.05, 0, 0];
        p.rot.Torso = [from.rot.Torso[0] - 0.05, 0, 0];
        break;
      case 'punch_left':
      case 'punch_right': {
        const side = clip === 'punch_left' ? 'L' : 'R';
        const jab = Math.sin(k * Math.PI);
        p.rot[`Shoulder${side}`] = [-0.5 - 1.1 * jab, 0, 0];
        p.rot[`Elbow${side}`] = [-1.4 * (1 - jab), 0, 0];
        p.rot.Torso = [0.1, (side === 'L' ? -1 : 1) * 0.35 * jab, 0];
        break;
      }
      case 'kick': {
        const kick = Math.sin(k * Math.PI);
        p.rot.UpperLegR = [-1.5 * kick, 0, 0];
        p.rot.LowerLegR = [1.2 * (1 - kick) * kick + 0.1, 0, 0];
        p.rot.Torso = [-0.2 * kick, 0, 0];
        p.rot.ShoulderL = [0.4 * kick, 0, 0.3];
        break;
      }
      case 'roll':
        // Tuck and tumble forward.
        p.pitch = k * Math.PI * 2;
        p.drop = Math.sin(k * Math.PI) * 0.5;
        for (const s of ['L', 'R'] as const) {
          p.rot[`UpperLeg${s}`] = [-1.6, 0, 0];
          p.rot[`LowerLeg${s}`] = [2.0, 0, 0];
          p.rot[`Shoulder${s}`] = [-1.2, 0, 0];
          p.rot[`Elbow${s}`] = [-1.6, 0, 0];
        }
        break;
      case 'interact':
        p.rot.ShoulderR = [-1.0, 0, -0.1];
        p.rot.ElbowR = [-0.35, 0, 0];
        p.rot.Torso = [0.35 * Math.sin(k * Math.PI), 0, 0];
        break;
      case 'hit':
      case 'hit_2': {
        const flinch = Math.sin(k * Math.PI);
        p.rot.Torso = [-0.35 * flinch, (clip === 'hit' ? 0.25 : -0.25) * flinch, 0];
        p.rot.Head = [-0.3 * flinch, 0, 0];
        p.rot.ShoulderL = [-0.6 * flinch, 0, 0.4];
        p.rot.ShoulderR = [-0.6 * flinch, 0, -0.4];
        break;
      }
      case 'death': {
        const fall = Math.min(1, this.deathT * 1.4);
        p.pitch = -1.45 * fall * fall;
        p.drop = HIP_HEIGHT * 0.75 * fall;
        p.rot.ShoulderL = [0.3, 0, 0.9 * fall];
        p.rot.ShoulderR = [0.3, 0, -0.9 * fall];
        p.rot.LowerLegL = [0.5 * fall, 0, 0];
        p.rot.Head = [-0.4 * fall, 0, 0];
        break;
      }
    }
    return p;
  }

  private apply(p: Pose): void {
    for (const name of JOINTS) {
      const [x, y, z] = p.rot[name];
      this.j[name].rotation.set(x, y, z);
    }
    const body = this.j.Body;
    body.position.set(0, HIP_HEIGHT - p.drop, 0);
    body.rotation.x += p.pitch;
    body.rotation.z += p.roll;
  }
}
