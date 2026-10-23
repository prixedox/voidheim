// Procedural pose layered over the pilot's clips: crouching, bending down to pick things up, dipping on
// landing, and turning the head toward where the camera looks. Applied after the animation mixer each
// frame, as small turns on top of whatever the clip set.
//
// The rig's feet are IK bones hung off the root, not the shins, so they stay planted on their own: the
// pose lowers the body (hips and thighs) and folds the legs to meet them.
import * as THREE from 'three';

/** Thigh bend at full crouch (radians); the shin turns back twice as far so the foot stays under the hips. */
const CROUCH_BEND = 0.75;
/** Hip-to-knee and knee-to-ankle length of the 1.8 m pilot (metres). */
const LEG_LENGTH = 0.42;
const PICKUP_SECONDS = 0.6;
const LAND_SECONDS = 0.25;

function bone(root: THREE.Object3D, name: string): THREE.Bone {
  const b = root.getObjectByName(name);
  if (!(b instanceof THREE.Bone)) throw new Error(`Pilot rig has no bone "${name}"`);
  return b;
}

/** What a bone held before last frame's offset, and what was written after it. */
interface Written {
  baseQ: THREE.Quaternion;
  baseP: THREE.Vector3;
  q: THREE.Quaternion;
  p: THREE.Vector3;
}

export class PilotPose {
  private readonly body: THREE.Bone;
  private readonly abdomen: THREE.Bone;
  private readonly torso: THREE.Bone;
  private readonly head: THREE.Bone;
  private readonly thighs: THREE.Bone[];
  private readonly shins: THREE.Bone[];
  private readonly q = new THREE.Quaternion();
  private readonly parentQ = new THREE.Quaternion();
  private readonly bodyQ = new THREE.Quaternion();
  private readonly v = new THREE.Vector3();
  /** The body's sideways (local +x) and up axes in world space; turning about +x leans toward +z, where the rig faces. */
  private readonly side = new THREE.Vector3();
  private readonly up = new THREE.Vector3();
  /**
   * A bone the current clip doesn't animate still holds what was written last frame; it goes back to its
   * base first, or the offsets would pile up frame after frame.
   */
  private readonly last = new Map<THREE.Bone, Written>();
  private crouch = 0;
  private pickupT = 0;
  private landT = 0;
  private headYaw = 0;

  constructor(private readonly root: THREE.Object3D) {
    this.body = bone(root, 'Body');
    this.abdomen = bone(root, 'Abdomen');
    this.torso = bone(root, 'Torso');
    this.head = bone(root, 'Head');
    this.thighs = [bone(root, 'UpperLegL'), bone(root, 'UpperLegR')];
    this.shins = [bone(root, 'LowerLegL'), bone(root, 'LowerLegR')];
  }

  pickup(): void {
    this.pickupT = PICKUP_SECONDS;
  }

  land(): void {
    this.landT = LAND_SECONDS;
  }

  /** Layer the pose over this frame's clip. `look` is the camera's yaw relative to the body (radians). */
  apply(dt: number, s: { crouched: boolean; look: number }): void {
    const ease = (from: number, to: number, rate: number) => from + (to - from) * Math.min(1, dt * rate);
    this.crouch = ease(this.crouch, s.crouched ? 1 : 0, 10);
    this.pickupT = Math.max(0, this.pickupT - dt);
    this.landT = Math.max(0, this.landT - dt);
    // A smooth 0 → 1 → 0 bump over each gesture.
    const bend = this.pickupT > 0 ? Math.sin((1 - this.pickupT / PICKUP_SECONDS) * Math.PI) : 0;
    const dip = this.landT > 0 ? Math.sin((1 - this.landT / LAND_SECONDS) * Math.PI) : 0;
    const knee = Math.max(this.crouch * CROUCH_BEND, bend * 0.9, dip * 0.45);
    const lean = this.crouch * 0.35 + bend * 0.6;

    for (const [b, l] of this.last) {
      if (b.quaternion.equals(l.q)) b.quaternion.copy(l.baseQ);
      if (b.position.equals(l.p)) b.position.copy(l.baseP);
    }
    this.root.getWorldQuaternion(this.bodyQ);
    this.side.set(1, 0, 0).applyQuaternion(this.bodyQ);
    this.up.set(0, 1, 0).applyQuaternion(this.bodyQ);

    // Thigh and shin swing the same angle opposite ways: the hips drop by both legs' lost height.
    this.edit(this.body, () => this.lower(this.body, 2 * LEG_LENGTH * (1 - Math.cos(knee))));
    for (const t of this.thighs) this.edit(t, () => this.turn(t, this.side, -knee));
    // Shins inherit the thigh's turn, so they go back twice as far to end up angled behind.
    for (const sh of this.shins) this.edit(sh, () => this.turn(sh, this.side, knee * 2));
    this.edit(this.abdomen, () => this.turn(this.abdomen, this.side, lean * 0.6));
    this.edit(this.torso, () => this.turn(this.torso, this.side, lean * 0.5));
    this.headYaw = ease(this.headYaw, THREE.MathUtils.clamp(Math.atan2(Math.sin(s.look), Math.cos(s.look)), -0.9, 0.9), 6);
    this.edit(this.head, () => this.turn(this.head, this.up, this.headYaw));
  }

  /** Run one bone's change, remembering its state before and after (see `last`). */
  private edit(b: THREE.Bone, change: () => void): void {
    let l = this.last.get(b);
    if (!l) this.last.set(b, (l = { baseQ: new THREE.Quaternion(), baseP: new THREE.Vector3(), q: new THREE.Quaternion(), p: new THREE.Vector3() }));
    l.baseQ.copy(b.quaternion);
    l.baseP.copy(b.position);
    change();
    l.q.copy(b.quaternion);
    l.p.copy(b.position);
  }

  /** Turn a bone by `angle` about a world-space axis. */
  private turn(b: THREE.Bone, axis: THREE.Vector3, angle: number): void {
    (b.parent as THREE.Object3D).getWorldQuaternion(this.parentQ);
    // local' = P⁻¹ · R · P · local, where P is the parent's world rotation.
    this.q.setFromAxisAngle(axis, angle).premultiply(this.parentQ.clone().invert()).multiply(this.parentQ);
    b.quaternion.premultiply(this.q);
  }

  /** Move a bone `drop` metres straight down in the world. */
  private lower(b: THREE.Bone, drop: number): void {
    const parent = b.parent as THREE.Object3D;
    b.getWorldPosition(this.v);
    this.v.y -= drop;
    b.position.copy(parent.worldToLocal(this.v));
  }
}
