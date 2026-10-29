// Ambient flyers: small flocks that make the moon feel inhabited between fights. By day, dark gliders wheel high
// over open ground; after dark, glowing moths drift low among the fungi. They're scenery: nothing hunts them
// and they hunt nothing. One instanced mesh draws them all; wings flap in the vertex shader.
import * as THREE from 'three';
import type { Biome } from '../sim/terrain';

const FLOCKS = 3;
const PER_FLOCK = 7;
const COUNT = FLOCKS * PER_FLOCK;

interface Look {
  /** Wingspan in metres. */
  span: number;
  color: THREE.Color;
  /** Height above the ground (metres), and how fast they fly. */
  height: number;
  speed: number;
  flap: number;
  /** Flocks wander within this ring around you (metres) and are replaced when you leave them behind. */
  near: number;
  far: number;
  /** Glowing: drawn additively, so they light up the dark. */
  glow: boolean;
}

const GLIDER: Look = { span: 2.4, color: new THREE.Color(0.06, 0.05, 0.09), height: 22, speed: 8, flap: 3, near: 25, far: 70, glow: false };
const MOTH: Look = { span: 0.35, color: new THREE.Color(1.4, 1.1, 0.45), height: 1.8, speed: 1.4, flap: 14, near: 3, far: 14, glow: true };

/** Where each kind lives: gliders over open country by day, moths in the fungal places by night. */
function lookFor(biome: Biome, night: boolean): Look | null {
  if (night) return biome === 'forest' || biome === 'marsh' || biome === 'plains' ? MOTH : null;
  return biome === 'plains' || biome === 'wastes' || biome === 'frost' ? GLIDER : null;
}

/** A body and two wings, flat; the shader lifts the wingtips. x runs tip to tip, z nose to tail. */
function wingGeometry(): THREE.BufferGeometry {
  const g = new THREE.BufferGeometry();
  // Left wing, right wing, and a slim body between them.
  const p = [
    0, 0, 0.18, -0.5, 0, -0.05, 0, 0, -0.2,
    0, 0, 0.18, 0, 0, -0.2, 0.5, 0, -0.05,
    -0.04, 0, 0.22, -0.04, 0, -0.3, 0.04, 0, -0.3,
  ];
  g.setAttribute('position', new THREE.Float32BufferAttribute(p, 3));
  g.computeVertexNormals();
  return g;
}

interface Flyer {
  pos: THREE.Vector3;
  vel: THREE.Vector3;
}

interface Flock {
  centre: THREE.Vector3;
  heading: number;
  flyers: Flyer[];
}

export class Flyers {
  private readonly mesh: THREE.InstancedMesh;
  private readonly material: THREE.MeshBasicMaterial;
  private readonly time = { value: 0 };
  private readonly rate = { value: 3 };
  private readonly flocks: Flock[] = [];
  private look: Look | null = null;
  private readonly m = new THREE.Matrix4();
  private readonly q = new THREE.Quaternion();
  private readonly s = new THREE.Vector3();

  constructor(
    scene: THREE.Scene,
    private readonly ground: (x: number, z: number) => number,
  ) {
    this.material = new THREE.MeshBasicMaterial({ side: THREE.DoubleSide });
    this.material.onBeforeCompile = (shader) => {
      shader.uniforms.flyTime = this.time;
      shader.uniforms.flyRate = this.rate;
      shader.vertexShader = shader.vertexShader
        .replace('#include <common>', '#include <common>\nuniform float flyTime;\nuniform float flyRate;\nattribute float flyPhase;')
        .replace('#include <begin_vertex>', `#include <begin_vertex>
// Wingtips beat up and down; the body stays put.
transformed.y += sin( flyTime * flyRate + flyPhase ) * abs( transformed.x ) * 0.9;`);
      if (!shader.vertexShader.includes('flyPhase')) throw new Error('Flyer wing patch failed: three.js chunks changed');
    };
    const geometry = wingGeometry();
    geometry.setAttribute('flyPhase', new THREE.InstancedBufferAttribute(Float32Array.from({ length: COUNT }, () => Math.random() * Math.PI * 2), 1));
    this.mesh = new THREE.InstancedMesh(geometry, this.material, COUNT);
    this.mesh.count = 0;
    // They roam a wide ring around you; per-instance culling isn't worth it for 21 tiny shapes.
    this.mesh.frustumCulled = false;
    scene.add(this.mesh);
  }

  /** Call every frame. `biome` and `night` pick who's out; `visible` is false underground and in orbit. */
  update(dt: number, time: number, focus: THREE.Vector3, biome: Biome, night: boolean, visible: boolean): void {
    this.time.value = time;
    const look = visible ? lookFor(biome, night) : null;
    if (look !== this.look) {
      this.look = look;
      this.flocks.length = 0;
      if (look) {
        this.material.color.copy(look.color);
        this.material.blending = look.glow ? THREE.AdditiveBlending : THREE.NormalBlending;
        this.material.transparent = look.glow;
        this.material.depthWrite = !look.glow;
        this.material.needsUpdate = true;
        this.rate.value = look.flap;
      }
    }
    if (!look) {
      this.mesh.count = 0;
      return;
    }
    // Keep three flocks around: a lost one is replaced on the far side of the ring.
    for (let i = this.flocks.length - 1; i >= 0; i--) {
      const c = this.flocks[i].centre;
      if (Math.hypot(c.x - focus.x, c.z - focus.z) > look.far * 1.3) this.flocks.splice(i, 1);
    }
    while (this.flocks.length < FLOCKS) this.flocks.push(this.spawn(focus, look));
    let n = 0;
    for (const f of this.flocks) {
      // The flock's centre drifts on a slowly turning heading.
      f.heading += (Math.sin(time * 0.13 + f.centre.x * 0.01) * 0.6) * dt;
      f.centre.x += Math.sin(f.heading) * look.speed * dt;
      f.centre.z += Math.cos(f.heading) * look.speed * dt;
      f.centre.y = this.ground(f.centre.x, f.centre.z) + look.height;
      for (const b of f.flyers) {
        // Steer toward the centre, apart from neighbours, with a little wobble of their own.
        const pull = f.centre.clone().sub(b.pos).multiplyScalar(0.6);
        for (const o of f.flyers) {
          if (o === b) continue;
          const away = b.pos.clone().sub(o.pos);
          const d = away.length();
          if (d < look.span * 2.5 && d > 1e-3) pull.addScaledVector(away, (look.span * 2.5 - d) / d * 2);
        }
        pull.x += Math.sin(time * 1.3 + b.pos.z) * look.speed * 0.4;
        pull.y += Math.sin(time * 0.9 + b.pos.x) * look.speed * 0.2;
        b.vel.addScaledVector(pull, dt).clampLength(0, look.speed * 1.4);
        b.pos.addScaledVector(b.vel, dt);
        const floor = this.ground(b.pos.x, b.pos.z) + 0.6;
        if (b.pos.y < floor) b.pos.y = floor;
        // Nose along the flight, banking into turns.
        const yaw = Math.atan2(b.vel.x, b.vel.z);
        this.q.setFromEuler(new THREE.Euler(-Math.atan2(b.vel.y, Math.hypot(b.vel.x, b.vel.z)), yaw, Math.sin(time + b.pos.x) * 0.3, 'YXZ'));
        this.mesh.setMatrixAt(n++, this.m.compose(b.pos, this.q, this.s.setScalar(look.span)));
      }
    }
    this.mesh.count = n;
    this.mesh.instanceMatrix.needsUpdate = true;
  }

  private spawn(focus: THREE.Vector3, look: Look): Flock {
    const a = Math.random() * Math.PI * 2;
    const r = look.near + Math.random() * (look.far - look.near);
    const x = focus.x + Math.cos(a) * r;
    const z = focus.z + Math.sin(a) * r;
    const centre = new THREE.Vector3(x, this.ground(x, z) + look.height, z);
    const flyers = Array.from({ length: PER_FLOCK }, () => ({
      pos: centre.clone().add(new THREE.Vector3((Math.random() - 0.5) * 6, (Math.random() - 0.5) * 2, (Math.random() - 0.5) * 6)),
      vel: new THREE.Vector3((Math.random() - 0.5) * look.speed, 0, (Math.random() - 0.5) * look.speed),
    }));
    return { centre, heading: Math.random() * Math.PI * 2, flyers };
  }
}
