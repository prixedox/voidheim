# VOIDHEIM

Valheim-inspired survival on an alien planet, in the browser (Three.js + TypeScript).

Your pod crashed. The air is poison: oxygen drains outside an O2 bubble. Harvest, fabricate better
tools, eat to grow stronger, build a walled outpost around O2 generators, hold it against night raids,
kill the Brood Mother in the plains, cross into the Shard Wastes, and end the Hive Queen.

```
npm install
npm run dev     # play at http://localhost:5173
npm test        # sim unit tests
npm run build   # static build in dist/
```

## Controls

| Action | Key |
|---|---|
| Move / sprint / jump | WASD / Shift / Space |
| Look | Mouse (click the game to capture it) |
| Strike or harvest | Left mouse |
| Block (25% damage, costs stamina) | Hold right mouse |
| Dodge roll (invulnerable while rolling) | F |
| Equip tool | 1–4 |
| Interact: fabricator, hatch doors, death caches | E |
| Inventory and eating food | Tab |
| Medkit | Q |
| Map | M |
| Build mode | B, then 1–6 piece, R rotate, LMB place, X dismantle (refund), V repair (near a fabricator) |
| Pause / settings | Esc |

## How it plays

- **Oxygen**: drains outside the pod's bubble or an O2 generator's; at zero you suffocate.
- **Food**: eat up to two different foods; each raises max health and stamina and fades as it digests.
- **Death**: you respawn at the nearest O2 generator. Your items stay in a death cache where you fell
  (yellow compass marker); tools stay with you.
- **Building**: you build on the level you stand on. Walls carry upper floors, ramps climb one storey,
  hatches open with E. Pieces have HP; walled-off creatures chew through them.
- **Raids**: every third night, if you're inside a generator's bubble, a swarm comes for your base.
- **Progression**: Multitool → Ferrite Drill → **Brood Mother** (orange beacon) → Plasma Cutter
  (needs her mandible) → void crystals → Crystal Lance → **Hive Queen** (violet beacon) → victory.
  Bosses telegraph their big attacks: dodge out of the red ring, and sidestep the queen's charge.

Progress autosaves to localStorage; prototype (v0.1) saves are migrated automatically.

## Code layout

`src/sim/` is pure, unit-tested game logic (terrain, items/crafting, vitals, food, combat, death caches,
building rules, bosses, fog-of-war, settings, save validation and migration). `src/game/` is the
Three.js world, base, creatures and synthesized audio; `src/ui/` is the DOM HUD and map.
Surface textures (terrain per biome, rock, base panels and plating, suit, fungus, creature hide) are CC0 from Poly Haven — see `public/textures/CREDITS.md`.
