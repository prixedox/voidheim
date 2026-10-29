// One-off world effects: chips and dust from hits, trees that topple, rocks that crumble, buildings that
// fall, pieces that pop into place, and pickups that fly into the pilot's hands.
import * as THREE from 'three';

const MAX_CHIPS = 600;
const MAX_DUST = 60;
const GRAVITY = 14;

interface Chip {
  pos: THREE.Vector3;
  vel: THREE.Vector3;
  rot: THREE.Euler;
  spin: THREE.Vector3;
  size: number;
  life: number;
}

const SMOKE = new THREE.Color(0.5, 0.48, 0.47);

interface Flame {
  sprite: THREE.Sprite;
  vel: THREE.Vector3;
  life: number;
}
const FLAME_LIFE = 0.16;
const RIPPLE_SECONDS = 0.8;
const BREATH = new THREE.Color(0.9, 0.95, 1);
const MAX_FLAMES = 40;

interface Dust {
  sprite: THREE.Sprite;
  vel: THREE.Vector3;
  life: number;
  max: number;
  grow: number;
  /** How fast it slows (per second): dust settles quickly, smoke keeps rising. */
  drag: number;
  opacity: number;
}

/** A transient object the effect owns until `step` reports it finished; then it is removed and `dispose`d. */
interface Motion {
  obj: THREE.Object3D;
  t: number;
  step: (m: Motion, dt: number) => boolean;
  dispose: () => void;
}

/** Feet height under (x, z) for something falling from y: terrain, or a floor it lands on. */
export type GroundAt = (x: number, z: number, y: number) => number;

function dustTexture(): THREE.Texture {
  const c = document.createElement('canvas');
  c.width = c.height = 64;
  const ctx = c.getContext('2d') as CanvasRenderingContext2D;
  const g = ctx.createRadialGradient(32, 32, 0, 32, 32, 32);
  g.addColorStop(0, 'rgba(255,255,255,0.9)');
  g.addColorStop(0.5, 'rgba(255,255,255,0.35)');
  g.addColorStop(1, 'rgba(255,255,255,0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 64, 64);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

export class Fx {
  private readonly chipMesh: THREE.InstancedMesh;
  private readonly live: Chip[] = [];
  private readonly chipColors: THREE.Color[] = [];
  private readonly dust: Dust[] = [];
  private readonly flames: Flame[] = [];
  private readonly rippleGeo = new THREE.RingGeometry(0.8, 1, 24);
  /** Additive, so overlapping tongues build a bright core. */
  private readonly flameMat = new THREE.SpriteMaterial({ map: dustTexture(), transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
  private readonly dustMap = dustTexture();
  private readonly motions: Motion[] = [];
  private readonly beamGeo = new THREE.CylinderGeometry(0.035, 0.035, 1, 6, 1, true);
  private readonly beamMats = new Map<number, THREE.MeshBasicMaterial>();
  private readonly m = new THREE.Matrix4();
  private readonly q = new THREE.Quaternion();
  private readonly v = new THREE.Vector3();

  constructor(
    private readonly scene: THREE.Scene,
    private readonly groundAt: GroundAt,
  ) {
    this.chipMesh = new THREE.InstancedMesh(new THREE.IcosahedronGeometry(0.5, 0), new THREE.MeshStandardMaterial({ roughness: 0.85, flatShading: true }), MAX_CHIPS);
    this.chipMesh.count = 0;
    this.chipMesh.castShadow = true;
    // Chips fly all over; one bounding sphere per frame isn't worth it.
    this.chipMesh.frustumCulled = false;
    this.chipMesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.chipMesh.setColorAt(0, new THREE.Color());
    scene.add(this.chipMesh);
  }

  /** Splinters, rock chips or blood flung out from `at`, mostly up and away. */
  chips(at: THREE.Vector3, color: THREE.Color, n: number, opts: { power?: number; size?: number; spread?: number } = {}): void {
    const power = opts.power ?? 4;
    const size = opts.size ?? 0.09;
    const spread = opts.spread ?? 0.2;
    for (let i = 0; i < n; i++) {
      if (this.live.length >= MAX_CHIPS) {
        this.live.shift();
        this.chipColors.shift();
      }
      const a = Math.random() * Math.PI * 2;
      const out = power * (0.4 + Math.random() * 0.6);
      this.live.push({
        pos: at.clone().add(new THREE.Vector3((Math.random() - 0.5) * spread, (Math.random() - 0.5) * spread, (Math.random() - 0.5) * spread)),
        vel: new THREE.Vector3(Math.cos(a) * out * 0.6, power * (0.5 + Math.random() * 0.7), Math.sin(a) * out * 0.6),
        rot: new THREE.Euler(Math.random() * 6, Math.random() * 6, Math.random() * 6),
        spin: new THREE.Vector3(Math.random() - 0.5, Math.random() - 0.5, Math.random() - 0.5).multiplyScalar(18),
        size: size * (0.5 + Math.random()),
        life: 1.4 + Math.random() * 0.9,
      });
      this.chipColors.push(color.clone().multiplyScalar(0.75 + Math.random() * 0.5));
    }
  }

  /** Soft puffs of dust (or snow, or spores) that billow and fade. */
  puff(at: THREE.Vector3, color: THREE.Color, n: number, size = 1): void {
    for (let i = 0; i < n; i++) {
      if (this.dust.length >= MAX_DUST) this.retireDust(this.dust[0]);
      const mat = new THREE.SpriteMaterial({ map: this.dustMap, color, transparent: true, depthWrite: false, opacity: 0.55 });
      const sprite = new THREE.Sprite(mat);
      sprite.position.copy(at).add(new THREE.Vector3((Math.random() - 0.5) * size, Math.random() * size * 0.4, (Math.random() - 0.5) * size));
      sprite.scale.setScalar(size * 0.6);
      this.scene.add(sprite);
      const a = Math.random() * Math.PI * 2;
      const max = 0.9 + Math.random() * 0.6;
      this.dust.push({ sprite, vel: new THREE.Vector3(Math.cos(a) * 0.8, 0.5 + Math.random() * 0.5, Math.sin(a) * 0.8), life: max, max, grow: size * 1.4, drag: 1.5, opacity: 0.55 });
    }
  }

  /** One wisp of chimney smoke: rises slowly, drifts with the wind, spreads and thins out. */
  smoke(at: THREE.Vector3, wind: number): void {
    if (this.dust.length >= MAX_DUST) this.retireDust(this.dust[0]);
    // It writes depth (past a small alpha cut), so the air pass fogs it at its own distance rather than as sky.
    const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: this.dustMap, color: SMOKE, transparent: true, depthWrite: true, alphaTest: 0.04, opacity: 0 }));
    sprite.position.copy(at).add(new THREE.Vector3((Math.random() - 0.5) * 0.15, 0, (Math.random() - 0.5) * 0.15));
    this.scene.add(sprite);
    const max = 3 + Math.random() * 1.5;
    const drift = 0.25 + wind * 0.9;
    this.dust.push({ sprite, vel: new THREE.Vector3(drift, 0.8 + Math.random() * 0.3, drift * 0.55), life: max, max, grow: 3.2, drag: 0.15, opacity: 0.85 });
  }

  /**
   * A felled tree: it tips away from the cutter, slowly then fast, thuds down with a spray of splinters,
   * lies a moment, and sinks into the ground. `fallYaw` is the direction it falls (radians, like `facing`).
   */
  topple(obj: THREE.Object3D, fallYaw: number, height: number, color: THREE.Color, onImpact: () => void, dispose: () => void): void {
    const axis = new THREE.Vector3(Math.cos(fallYaw), 0, -Math.sin(fallYaw));
    const start = obj.quaternion.clone();
    const base = obj.position.clone();
    const flat = Math.PI / 2 - 0.08;
    let impactAt: number | null = null;
    this.add(obj, dispose, (m, dt) => {
      m.t += dt;
      const angle = Math.min(flat, 0.9 * m.t * m.t + 0.05 * m.t);
      obj.quaternion.copy(this.q.setFromAxisAngle(axis, angle)).multiply(start);
      if (impactAt === null && angle >= flat) {
        impactAt = m.t;
        const along = new THREE.Vector3(Math.sin(fallYaw), 0, Math.cos(fallYaw));
        for (const k of [0.35, 0.65, 0.95]) {
          const p = base.clone().addScaledVector(along, height * k);
          p.y = this.groundAt(p.x, p.z, base.y + 1) + 0.2;
          this.chips(p, color, 8, { power: 3.5, size: 0.1 });
          this.puff(p, new THREE.Color(0.55, 0.5, 0.45), 2, 1.4);
        }
        onImpact();
      }
      if (impactAt === null) return false;
      // Lies still for 1.4 s, then sinks for 1.2 s.
      const lying = m.t - impactAt;
      if (lying > 1.4) obj.position.y = base.y - (lying - 1.4) * 1.2;
      return lying > 2.6;
    });
  }

  /** A rock or vein breaking apart: it shudders, a burst of chips and dust, and it shrinks into the ground. */
  crumble(obj: THREE.Object3D, size: number, color: THREE.Color, dispose: () => void): void {
    const centre = obj.position.clone().add(new THREE.Vector3(0, size * 0.4, 0));
    this.chips(centre, color, 26, { power: 4.5, size: 0.08 + size * 0.05, spread: size * 0.7 });
    this.puff(centre, new THREE.Color(0.6, 0.57, 0.53), 4, size * 1.2);
    const s0 = obj.scale.x;
    const y0 = obj.position.y;
    this.add(obj, dispose, (m, dt) => {
      m.t += dt;
      const k = Math.max(0, 1 - m.t / 0.35);
      obj.scale.setScalar(s0 * (0.25 + 0.75 * k));
      obj.position.y = y0 - (1 - k) * size * 0.4;
      obj.rotation.z = Math.sin(m.t * 70) * 0.05 * k;
      return m.t >= 0.35;
    });
  }

  /** A building piece losing its footing: it tips, drops, raises dust and sinks out of sight. */
  collapse(obj: THREE.Object3D, color: THREE.Color, dispose: () => void): void {
    const tipAxis = new THREE.Vector3(Math.random() - 0.5, 0, Math.random() - 0.5).normalize();
    const start = obj.quaternion.clone();
    const y0 = obj.position.y;
    const floor = this.groundAt(obj.position.x, obj.position.z, y0 - 0.1);
    let vy = 0;
    let landed = false;
    this.add(obj, dispose, (m, dt) => {
      m.t += dt;
      obj.quaternion.copy(this.q.setFromAxisAngle(tipAxis, Math.min(0.7, m.t * 1.2))).multiply(start);
      if (!landed) {
        vy -= GRAVITY * dt;
        obj.position.y += vy * dt;
        if (obj.position.y <= floor || m.t > 0.9) {
          landed = true;
          m.t = Math.max(m.t, 0.5);
          const at = obj.position.clone();
          at.y = Math.max(floor, at.y) + 0.4;
          this.chips(at, color, 14, { power: 3, size: 0.1, spread: 1.2 });
          this.puff(at, new THREE.Color(0.6, 0.58, 0.55), 4, 1.6);
        }
      } else {
        obj.position.y -= dt * 1.4;
      }
      return landed && m.t > 1.8;
    });
  }

  /** A glowing line from a to b that fades out over `seconds` (beams, arcs). */
  beam(a: THREE.Vector3, b: THREE.Vector3, color: number, seconds: number): void {
    let mat = this.beamMats.get(color);
    if (!mat) this.beamMats.set(color, (mat = new THREE.MeshBasicMaterial({ color, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false })));
    const mesh = new THREE.Mesh(this.beamGeo, mat);
    const len = a.distanceTo(b);
    mesh.position.copy(a).lerp(b, 0.5);
    mesh.scale.set(1, len, 1);
    mesh.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), b.clone().sub(a).normalize());
    this.scene.add(mesh);
    this.motions.push({ obj: mesh, t: 0, step: (m, dt) => (m.t += dt) >= seconds, dispose: () => undefined });
  }

  /** A freshly placed piece settles in with a small overshoot. */
  popIn(obj: THREE.Object3D): void {
    const s = obj.scale.clone();
    let t = 0;
    const tick = (dt: number): boolean => {
      t += dt;
      const k = Math.min(1, t / 0.28);
      // Back-out easing: past full size, then back.
      const e = 1 + 2.2 * (k - 1) ** 3 + 1.2 * (k - 1) ** 2;
      obj.scale.set(s.x * e, s.y * e, s.z * e);
      return k >= 1;
    };
    this.motions.push({ obj: new THREE.Object3D(), t: 0, step: (_m, dt) => tick(dt), dispose: () => obj.scale.copy(s) });
    this.puff(obj.position.clone(), new THREE.Color(0.65, 0.62, 0.58), 3, 1);
  }

  /** A picked plant or loot lifts, shrinks and flies to `target` (the pilot's hands). */
  absorb(obj: THREE.Object3D, target: () => THREE.Vector3, dispose: () => void): void {
    const from = obj.position.clone();
    const s0 = obj.scale.clone();
    this.add(obj, dispose, (m, dt) => {
      m.t += dt;
      const k = Math.min(1, m.t / 0.45);
      const e = k * k * (3 - 2 * k);
      obj.position.lerpVectors(from, target(), e);
      obj.position.y += Math.sin(k * Math.PI) * 0.5;
      obj.scale.copy(s0).multiplyScalar(1 - 0.85 * e);
      obj.rotation.y += dt * 8;
      return k >= 1;
    });
  }

  /** Something broke the surface of a pool at `at`: droplets thrown up, and a ring spreading out. */
  splash(at: THREE.Vector3, color: THREE.Color, size: number): void {
    this.chips(at.clone().add(new THREE.Vector3(0, 0.1, 0)), color, Math.round(4 + size * 6), { power: 2 + size * 2, size: 0.04 + size * 0.03, spread: 0.3 * size });
    const ring = new THREE.Mesh(this.rippleGeo, new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.6, depthWrite: false, side: THREE.DoubleSide }));
    ring.rotation.x = -Math.PI / 2;
    ring.position.copy(at).setY(at.y + 0.04);
    this.add(ring, () => (ring.material as THREE.Material).dispose(), (m, dt) => {
      m.t += dt;
      const k = m.t / RIPPLE_SECONDS;
      ring.scale.setScalar(0.3 + size * 1.6 * k);
      (ring.material as THREE.MeshBasicMaterial).opacity = 0.6 * (1 - k);
      return k >= 1;
    });
  }

  /** A breath fogging in the cold at `at`, drifting along `dir`. */
  breath(at: THREE.Vector3, dir: THREE.Vector3): void {
    if (this.dust.length >= MAX_DUST) this.retireDust(this.dust[0]);
    const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: this.dustMap, color: BREATH, transparent: true, depthWrite: false, opacity: 0 }));
    sprite.position.copy(at);
    this.scene.add(sprite);
    const max = 1.1;
    this.dust.push({ sprite, vel: dir.clone().multiplyScalar(0.5).add(new THREE.Vector3(0, 0.15, 0)), life: max, max, grow: 0.45, drag: 0.8, opacity: 0.4 });
  }

  /** A jet of flame from a nozzle at `at`, blowing along `dir` (a unit vector): one short-lived glowing tongue. */
  flame(at: THREE.Vector3, dir: THREE.Vector3): void {
    if (this.flames.length >= MAX_FLAMES) this.retireFlame(this.flames[0]);
    const sprite = new THREE.Sprite(this.flameMat.clone());
    sprite.position.copy(at);
    sprite.scale.setScalar(0.32);
    this.scene.add(sprite);
    const vel = dir.clone().multiplyScalar(6 + Math.random() * 3).add(new THREE.Vector3((Math.random() - 0.5) * 0.8, 0, (Math.random() - 0.5) * 0.8));
    this.flames.push({ sprite, vel, life: FLAME_LIFE });
  }

  private retireFlame(f: Flame): void {
    this.flames.splice(this.flames.indexOf(f), 1);
    this.scene.remove(f.sprite);
    f.sprite.material.dispose();
  }

  update(dt: number): void {
    for (const f of [...this.flames]) {
      f.life -= dt;
      if (f.life <= 0) {
        this.retireFlame(f);
        continue;
      }
      const k = f.life / FLAME_LIFE;
      f.sprite.position.addScaledVector(f.vel, dt);
      // Hot white-blue at the nozzle, cooling to orange, shrinking as it burns out.
      f.sprite.material.color.setRGB(1, 0.55 + 0.45 * k, 0.25 + 0.75 * k * k);
      f.sprite.material.opacity = k;
      f.sprite.scale.setScalar(0.12 + 0.28 * k);
    }
    let n = 0;
    for (let i = this.live.length - 1; i >= 0; i--) {
      const c = this.live[i];
      c.life -= dt;
      if (c.life <= 0) {
        this.live.splice(i, 1);
        this.chipColors.splice(i, 1);
        continue;
      }
      c.vel.y -= GRAVITY * dt;
      c.pos.addScaledVector(c.vel, dt);
      const floor = this.groundAt(c.pos.x, c.pos.z, c.pos.y + 0.3) + c.size * 0.4;
      if (c.pos.y < floor) {
        c.pos.y = floor;
        c.vel.y *= -0.3;
        c.vel.x *= 0.5;
        c.vel.z *= 0.5;
        c.spin.multiplyScalar(0.5);
      }
      c.rot.x += c.spin.x * dt;
      c.rot.y += c.spin.y * dt;
      c.rot.z += c.spin.z * dt;
    }
    for (let i = 0; i < this.live.length; i++) {
      const c = this.live[i];
      const s = c.size * Math.min(1, c.life / 0.4);
      this.m.compose(c.pos, this.q.setFromEuler(c.rot), this.v.set(s, s, s));
      this.chipMesh.setMatrixAt(n, this.m);
      this.chipMesh.setColorAt(n, this.chipColors[i]);
      n++;
    }
    this.chipMesh.count = n;
    this.chipMesh.instanceMatrix.needsUpdate = true;
    if (this.chipMesh.instanceColor) this.chipMesh.instanceColor.needsUpdate = true;

    for (const d of [...this.dust]) {
      d.life -= dt;
      if (d.life <= 0) {
        this.retireDust(d);
        continue;
      }
      d.sprite.position.addScaledVector(d.vel, dt);
      d.vel.multiplyScalar(1 - dt * d.drag);
      const k = 1 - d.life / d.max;
      d.sprite.scale.setScalar(d.grow * (0.45 + k));
      // Fades in over its first moments (smoke shouldn't pop out of a chimney) and out over its life.
      (d.sprite.material as THREE.SpriteMaterial).opacity = d.opacity * Math.min(1, k * 8) * (1 - k);
    }

    for (const m of [...this.motions]) {
      if (!m.step(m, dt)) continue;
      this.motions.splice(this.motions.indexOf(m), 1);
      this.scene.remove(m.obj);
      m.dispose();
    }
  }

  private add(obj: THREE.Object3D, dispose: () => void, step: (m: Motion, dt: number) => boolean): void {
    if (!obj.parent) this.scene.add(obj);
    this.motions.push({ obj, t: 0, step, dispose });
  }

  private retireDust(d: Dust): void {
    this.dust.splice(this.dust.indexOf(d), 1);
    this.scene.remove(d.sprite);
    d.sprite.material.dispose();
  }
}
