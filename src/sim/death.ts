// Death caches (Valheim's tombstone). Pure.
import { add, type Inventory, type Item, type Progress } from './items';

export interface DeathCache {
  id: number;
  x: number;
  z: number;
  inventory: Inventory;
}

/** Tools stay with the player: losing them in a two-zone world could soft-lock progress. Items drop. */
export function dropOnDeath(
  p: Progress,
  caches: DeathCache[],
  at: { x: number; z: number },
  id: number,
): { progress: Progress; caches: DeathCache[] } {
  const items = Object.fromEntries(Object.entries(p.inventory).filter(([, qty]) => (qty ?? 0) > 0)) as Inventory;
  if (Object.keys(items).length === 0) return { progress: p, caches };
  return { progress: { ...p, inventory: {} }, caches: [...caches, { id, x: at.x, z: at.z, inventory: items }] };
}

export function recoverCache(p: Progress, caches: DeathCache[], id: number): { progress: Progress; caches: DeathCache[] } {
  const cache = caches.find((c) => c.id === id);
  if (!cache) throw new Error(`recoverCache: no cache with id ${id}`);
  let inventory = p.inventory;
  for (const [item, qty] of Object.entries(cache.inventory) as [Item, number][]) inventory = add(inventory, item, qty);
  return { progress: { ...p, inventory }, caches: caches.filter((c) => c.id !== id) };
}
