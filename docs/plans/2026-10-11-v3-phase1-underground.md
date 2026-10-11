# v3 phase 1 — Underground and terrain

Parent plan: `2026-10-11-v3-valheim-scale.md`, phase 1. Branch `v3-phase1`.

## 1.1 Terrain modification — done

- **Edit grid (sim).** `src/sim/terraform.ts`: height deltas on a grid three times finer than the terrain
  mesh (~1.06 m), stored sparsely (`Map<cellKey, metres>`), clamped to ±4 m. A paved mask on the same
  grid. Brushes: dig (−0.5 m, yields regolith), raise (+0.5 m, costs regolith), level (to the height
  under your feet), pave (cosmetic road, costs regolith). Hard-edged falloff so repeated digs make walls.
  No edits in acid. Ground height = base terrain + bilinear delta. Biomes and acid stay on base height.
- **Rendering.** The base terrain mesh stays. Each 8×8-cell chunk holding edits gets a patch mesh at the
  edit resolution; the base mesh discards fragments under patched chunks (mask texture). Patch heights
  are the base mesh's own interpolation plus the delta, so chunk borders line up exactly.
- **Walls hold.** Moving up an edited slope steeper than 1.5 is refused for creatures, and for the player
  unless a jump has carried their feet above it. Natural terrain keeps its old rules.
- **Tool.** Terraformer (Fabricator L1: regolith 6, flint 4, biomass 2). In hand: LMB applies, T cycles
  dig / raise / level / pave. A ground ring shows the brush.
- **Save** v4: edits and paving as sparse quantised lists. Nodes within a brush settle onto the new ground.

## 1.2 Dungeons — done

- **Pocket space.** Each dungeon interior is built at its own spot far outside the map
  (x ≥ 2000). Ground height, collisions, creatures and loot all work unchanged there; the world just
  answers "dungeon floor" for those coordinates. Weather, sky, void storm and wild spawns are off inside;
  oxygen keeps draining (the suit, not the planet, is the clock).
- **Layout (sim).** `src/sim/dungeon.ts`: seeded grid layout of rooms and corridors from a room kit,
  entrance room, a reward room at the far end of the main path, side rooms with chests. Every room is
  reachable (tested for 50 seeds per kind).
- **Kinds.** Spore Crypt (forest), Drowned Vault (marsh, replaces the surface vaults; Spore Key opens it),
  Ice Cave (frost), Hive Tunnel (wastes). Each has its own palette inks, wall pattern, guard roster,
  trap and loot table.
- **Inside.** Dark: low ambient light, the suit's head lamp, glowing room fixtures. Traps: spore vents
  (poison puffs) and acid/ice floor plates that hurt. Chests loot once (saved). Guards spawn when you enter
  and stay dead per visit; a cleared reward room stays cleared (saved).
- **Entrances.** Surface POIs with a door; E enters, the exit door returns you outside.

## 1.3 Minibosses — done

One per kind guarding the reward room, each with a telegraphed attack and a unique drop that feeds one
top-tier recipe of its biome: Spore Warden → Warden Heart (duralloy-tier utility), Drowned Sentinel →
Sentinel Core, Ice Matriarch → Matriarch Fang, Hive Tyrant → Tyrant Carapace.

## 1.4 Verification — done

Ladder test covers dungeon loot and miniboss drops; unit tests for terraform and layouts; save round-trip
and v3 → v4 migration; browser run: dig a moat, reload, it stays; enter each dungeon kind, loot, kill the
miniboss, leave; fps at the base after heavy terraforming.

## Execution notes (2026-10-11)

- **Deviation:** dungeons are breathable (the old air scrubbers still run) instead of draining oxygen: with
  10–13 rooms the oxygen clock made them a race against the suit rather than a fight.
- **Deviation:** ordinary guards respawn after a reload (killed guards are remembered for the session only);
  chests and minibosses are saved.
- Patch seams: sub-pixel cracks between terrain patches and the base mesh were fixed by letting each patch
  overlap the base by 5 cm, rather than with skirts.
- v3 saves load as v4 with untouched terrain; depleted-node timers reset because vault salvage moved underground.
- Verified in the browser: dig/raise/level/pave persist across reload; a 2 m moat stops the player; all four
  dungeon kinds enter, fight, loot, clear and exit; saving underground resumes underground; miniboss slams
  telegraph and hit; 60 fps underground on the reference laptop.
