// Recovery drones: when you die, a drone flies from home to your dropped cache and carries it back, so a
// death costs a wait (or a walk to meet it), never a naked run across the map.
import * as THREE from 'three';
import { inPocket } from '../sim/dungeon';
import { SPAWN_Z } from '../sim/save';
import { disposeGeometry, makeDrone } from './models';
import type { Game } from './game';

const SPEED = 6;
const CRUISE = 7;
/** Caches this close to home stay where they are. */
export const HOME_RADIUS = 12;

interface Run {
  /** The cache it's fetching, or null once that cache was picked up by hand (it flies home empty). */
  cacheId: number | null;
  carrying: boolean;
  mesh: THREE.Group;
  pos: THREE.Vector3;
}

export class RecoveryDrones {
  private readonly runs: Run[] = [];

  constructor(private readonly g: Game) {}

  /** Where caches are brought: beside your bunk, or in front of the pod. */
  home(): { x: number; z: number } {
    const s = this.g.spawn;
    return s ? { x: s.x + 2, z: s.z } : { x: -3, z: SPAWN_Z };
  }

  update(dt: number, time: number): void {
    const g = this.g;
    const home = this.home();
    for (const c of g.caches) {
      // Drones don't fly underground; caches in dungeons wait for you.
      if (inPocket(c.x) || Math.hypot(c.x - home.x, c.z - home.z) < HOME_RADIUS || this.runs.some((r) => r.cacheId === c.id)) continue;
      const mesh = makeDrone();
      const pos = new THREE.Vector3(home.x, g.world.height(home.x, home.z) + CRUISE, home.z);
      mesh.position.copy(pos);
      g.world.scene.add(mesh);
      this.runs.push({ cacheId: c.id, carrying: false, mesh, pos });
      g.hint('drone', 'A recovery drone is flying out to fetch what you dropped. Wait at home, or meet it on the way (yellow marker).');
    }
    for (const run of [...this.runs]) {
      const cache = run.cacheId === null ? undefined : g.caches.find((c) => c.id === run.cacheId);
      if (run.cacheId !== null && !cache) run.cacheId = null;
      const goingHome = !cache || run.carrying;
      const target = goingHome ? home : cache;
      const dx = target.x - run.pos.x;
      const dz = target.z - run.pos.z;
      const d = Math.hypot(dx, dz);
      const step = Math.min(d, SPEED * dt);
      if (d > 1e-6) {
        run.pos.x += (dx / d) * step;
        run.pos.z += (dz / d) * step;
        run.mesh.rotation.y = Math.atan2(dx, dz);
      }
      // Cruise high, settle low over the pickup and the drop.
      const ground = g.world.height(run.pos.x, run.pos.z);
      const low = d < 4 ? 1.6 + (CRUISE - 1.6) * (d / 4) : CRUISE;
      run.pos.y += (ground + low - run.pos.y) * Math.min(1, dt * 3);
      run.mesh.position.set(run.pos.x, run.pos.y + Math.sin(time * 3) * 0.08, run.pos.z);
      for (const r of run.mesh.children) if (r.name === 'rotor') r.rotation.y += dt * 40;

      if (!goingHome && d < 0.3) run.carrying = true;
      // The cache hangs under the drone and its saved position follows.
      if (cache && run.carrying) g.moveCache(cache.id, run.pos.x, run.pos.z, run.pos.y - 1.1);
      if (goingHome && d < 0.3) {
        if (cache) {
          g.moveCache(cache.id, home.x, home.z, null);
          g.hud.message('The recovery drone brought your cache home.');
          g.save();
        }
        g.world.scene.remove(run.mesh);
        disposeGeometry(run.mesh);
        this.runs.splice(this.runs.indexOf(run), 1);
      }
    }
  }
}
