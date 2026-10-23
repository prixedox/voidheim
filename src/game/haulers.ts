// Hauler drones: each powered pad sends its drone on a job every few seconds — emptying drills, machines and
// fabricator queues into crates, or feeding machines from crates (sim/automation.ts plans the job). The goods
// move when the job is planned, so nothing is lost if you leave mid-flight; the drone's trip shows it.
import * as THREE from 'three';
import { applyHaul, planHaul, type Holder } from '../sim/automation';
import { disposeGeometry, makeDrone } from './models';
import type { BuiltPiece } from './base';
import type { Game } from './game';

const JOB_EVERY = 5;
const SPEED = 12;
const CRUISE = 4;

interface Trip {
  mesh: THREE.Group;
  /** Pad → source → destination → pad. */
  legs: THREE.Vector3[];
  leg: number;
}

export class Haulers {
  private readonly cooldown = new Map<BuiltPiece, number>();
  private readonly trips = new Map<BuiltPiece, Trip>();

  constructor(private readonly g: Game) {}

  update(dt: number, time: number): void {
    const g = this.g;
    for (const pad of g.base.ofKind('hauler')) {
      this.fly(pad, dt, time);
      const cd = (this.cooldown.get(pad) ?? 0) - dt;
      this.cooldown.set(pad, cd);
      if (cd > 0 || !pad.powered || this.trips.has(pad)) continue;
      this.cooldown.set(pad, JOB_EVERY);
      const holders = g.base.pieces.filter((p) => p.state);
      const job = planHaul(holders.map((p): Holder => ({ x: p.data.x, z: p.data.z, state: p.state as NonNullable<BuiltPiece['state']> })), pad.data);
      if (!job) continue;
      const from = holders[job.from];
      const to = holders[job.to];
      const moved = applyHaul(from.state as NonNullable<BuiltPiece['state']>, to.state as NonNullable<BuiltPiece['state']>, job);
      from.state = moved.from;
      to.state = moved.to;
      const at = (p: BuiltPiece) => p.obj.position.clone().add(new THREE.Vector3(0, CRUISE, 0));
      const mesh = makeDrone();
      mesh.position.copy(at(pad));
      g.world.scene.add(mesh);
      this.trips.set(pad, { mesh, legs: [at(from), at(to), at(pad)], leg: 0 });
      g.hint('hauler', 'Hauler drones empty drills and machines into crates, and feed smelters, kilns and the rest from crates, within 60 m of their pad.');
    }
    // Pads that were removed take their drones with them.
    for (const [pad, trip] of this.trips) if (!g.base.pieces.includes(pad)) this.land(pad, trip);
  }

  private fly(pad: BuiltPiece, dt: number, time: number): void {
    const trip = this.trips.get(pad);
    if (!trip) return;
    const target = trip.legs[trip.leg];
    const to = target.clone().sub(trip.mesh.position);
    const d = to.length();
    const step = Math.min(d, SPEED * dt);
    if (d > 1e-6) trip.mesh.position.addScaledVector(to, step / d);
    trip.mesh.position.y += Math.sin(time * 4) * 0.01;
    for (const r of trip.mesh.children) if (r.name === 'rotor') r.rotation.y += dt * 40;
    if (d < 0.3 && ++trip.leg >= trip.legs.length) this.land(pad, trip);
  }

  private land(pad: BuiltPiece, trip: Trip): void {
    this.g.world.scene.remove(trip.mesh);
    disposeGeometry(trip.mesh);
    this.trips.delete(pad);
  }
}
