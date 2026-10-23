// Death caches: what you carry (but not what you wear or hold) drops where you fell; a recovery drone
// brings it home. Pure.
import { merge, type Inventory } from './items';
import type { GearInstance, Slot } from './gear';
import { toggleEquip, type Progress } from './progress';

export interface DeathCache {
  id: number;
  x: number;
  z: number;
  inventory: Inventory;
  gear: GearInstance[];
  /** What was worn, re-equipped on recovery where the slot is free (empty since equipped gear stays on you). */
  equipped: Partial<Record<Slot, number>>;
}

export function dropOnDeath(
  p: Progress,
  caches: DeathCache[],
  at: { x: number; z: number },
  id: number,
): { progress: Progress; caches: DeathCache[] } {
  const worn = new Set(Object.values(p.equipped));
  const dropped = p.gear.filter((g) => !worn.has(g.uid));
  if (Object.keys(p.inventory).length === 0 && dropped.length === 0) return { progress: p, caches };
  const cache: DeathCache = { id, x: at.x, z: at.z, inventory: p.inventory, gear: dropped, equipped: {} };
  return { progress: { ...p, inventory: {}, gear: p.gear.filter((g) => worn.has(g.uid)) }, caches: [...caches, cache] };
}

export function recoverCache(p: Progress, caches: DeathCache[], id: number): { progress: Progress; caches: DeathCache[] } {
  const cache = caches.find((c) => c.id === id);
  if (!cache) throw new Error(`recoverCache: no cache with id ${id}`);
  // Uids from the cache may collide with gear crafted since death: renumber them.
  let nextUid = p.nextUid;
  const renumber = new Map<number, number>();
  const gear = cache.gear.map((g) => {
    renumber.set(g.uid, nextUid);
    return { ...g, uid: nextUid++ };
  });
  let progress: Progress = { ...p, inventory: merge(p.inventory, cache.inventory), gear: [...p.gear, ...gear], nextUid };
  for (const [slot, uid] of Object.entries(cache.equipped) as [Slot, number][]) {
    const fresh = renumber.get(uid);
    if (fresh !== undefined && progress.equipped[slot] === undefined) progress = toggleEquip(progress, fresh);
  }
  return { progress, caches: caches.filter((c) => c.id !== id) };
}
