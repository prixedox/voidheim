// Base power: sources, batteries, consumers and pylons linked into networks by distance. Pure.
//
// Units: power in kW, energy in kJ (kW·s). Each tick a network serves its consumers in priority order
// from what its sources make plus what its batteries hold; surplus charges the batteries.

/** How a piece takes part in a power network. */
export type PowerSpec =
  | { role: 'source'; output: number }
  | { role: 'battery'; capacity: number }
  | { role: 'consumer'; demand: number; priority: number }
  | { role: 'pylon' };

/** Any power piece links to another within this distance; a pylon reaches PYLON_REACH. */
export const LINK_REACH = 4;
export const PYLON_REACH = 15;

/** Consumer priorities: lower is served first when power runs short. */
export const PRIORITY = { lifeSupport: 0, comfort: 1, defence: 2, industry: 3 } as const;

export interface PowerNode {
  x: number;
  z: number;
  spec: PowerSpec;
  /** What a source makes right now (kW): solar by daylight, a burner only while fuelled. */
  supply: number;
  /** What a consumer wants right now (kW); idle machines want nothing. */
  demand: number;
  /** Battery charge (kJ); 0 for everything else. */
  charge: number;
}

export interface NetworkSummary {
  supply: number;
  demand: number;
  /** Demand actually served. */
  served: number;
  stored: number;
  capacity: number;
}

export interface PowerResult {
  /** Per node: a consumer got its power this tick (always true for non-consumers). */
  powered: boolean[];
  /** Per node: battery charge after the tick. */
  charge: number[];
  /** Per node: index into `networks`. */
  network: number[];
  networks: NetworkSummary[];
}

function reach(n: PowerNode): number {
  return n.spec.role === 'pylon' ? PYLON_REACH : LINK_REACH;
}

/** Network index of each node: nodes connect when within the larger of their two reaches. */
export function linkNetworks(nodes: PowerNode[]): number[] {
  const parent = nodes.map((_, i) => i);
  const find = (i: number): number => (parent[i] === i ? i : (parent[i] = find(parent[i])));
  for (let i = 0; i < nodes.length; i++) {
    for (let j = i + 1; j < nodes.length; j++) {
      const r = Math.max(reach(nodes[i]), reach(nodes[j]));
      if (Math.hypot(nodes[i].x - nodes[j].x, nodes[i].z - nodes[j].z) <= r) parent[find(i)] = find(j);
    }
  }
  const ids = new Map<number, number>();
  return nodes.map((_, i) => {
    const root = find(i);
    if (!ids.has(root)) ids.set(root, ids.size);
    return ids.get(root) as number;
  });
}

export function stepPower(nodes: PowerNode[], dt: number): PowerResult {
  if (dt <= 0) throw new Error(`stepPower: dt must be positive, got ${dt}`);
  const network = linkNetworks(nodes);
  const count = network.reduce((m, n) => Math.max(m, n + 1), 0);
  const powered = nodes.map((n) => n.spec.role !== 'consumer');
  const charge = nodes.map((n) => n.charge);
  const networks: NetworkSummary[] = [];
  for (let id = 0; id < count; id++) {
    const members = nodes.map((_, i) => i).filter((i) => network[i] === id);
    const supply = members.reduce((s, i) => s + (nodes[i].spec.role === 'source' ? nodes[i].supply : 0), 0);
    const batteries = members.filter((i) => nodes[i].spec.role === 'battery');
    const capacity = batteries.reduce((s, i) => s + (nodes[i].spec as { capacity: number }).capacity, 0);
    const stored = batteries.reduce((s, i) => s + nodes[i].charge, 0);
    const consumers = members
      .filter((i) => nodes[i].spec.role === 'consumer' && nodes[i].demand > 0)
      .sort((a, b) => (nodes[a].spec as { priority: number }).priority - (nodes[b].spec as { priority: number }).priority);
    const demand = consumers.reduce((s, i) => s + nodes[i].demand, 0);
    // What this tick can deliver: the sources' output plus the batteries emptied over the tick.
    let available = supply + stored / dt;
    let served = 0;
    for (const i of consumers) {
      // Brownout: whoever doesn't fit goes dark; a smaller, lower-priority load may still fit.
      if (nodes[i].demand > available + 1e-9) {
        powered[i] = false;
        continue;
      }
      powered[i] = true;
      available -= nodes[i].demand;
      served += nodes[i].demand;
    }
    // Idle machines count as powered while the network has anything to give them.
    for (const i of members) if (nodes[i].spec.role === 'consumer' && nodes[i].demand === 0) powered[i] = supply > 0 || stored > 0;
    // Surplus charges, deficit drains, shared across batteries by their size.
    const net = (supply - served) * dt;
    const after = Math.min(capacity, Math.max(0, stored + net));
    for (const i of batteries) {
      const cap = (nodes[i].spec as { capacity: number }).capacity;
      charge[i] = capacity > 0 ? (after * cap) / capacity : 0;
    }
    networks.push({ supply, demand, served, stored: after, capacity });
  }
  return { powered, charge, network, networks };
}

/**
 * Take `amount` kJ out of one network's batteries (a teleport jump). Returns the new charge per node, or
 * null if the network doesn't hold that much.
 */
export function drawEnergy(nodes: PowerNode[], network: number[], id: number, amount: number): number[] | null {
  const batteries = nodes.map((_, i) => i).filter((i) => network[i] === id && nodes[i].spec.role === 'battery');
  const stored = batteries.reduce((s, i) => s + nodes[i].charge, 0);
  if (stored + 1e-9 < amount) return null;
  const keep = stored > 0 ? (stored - amount) / stored : 0;
  return nodes.map((n, i) => (batteries.includes(i) ? n.charge * keep : n.charge));
}

/** Solar output for 0 (night) … 1 (full day); panels give a trickle at dawn and dusk. */
export function solarOutput(peak: number, daylight: number): number {
  return peak * Math.max(0, Math.min(1, daylight));
}
