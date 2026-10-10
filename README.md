# VOIDHEIM

Valheim-inspired survival on an alien planet, in the browser (Three.js + TypeScript).

Your pod crashed. The air is poison: oxygen drains outside an O2 bubble. Harvest, fabricate better
tools, build an outpost with O2 generators, survive night raids, cross into the Shard Wastes, and kill
the Hive Queen under the violet beacon.

```
npm install
npm run dev     # play at http://localhost:5173
npm test        # sim unit tests
npm run build
```

Controls: WASD move, Shift sprint, Space jump, mouse look, LMB strike/harvest, 1–4 equip tool,
Q medkit, E fabricator (near the pod or a built fabricator), B build mode
(1–4 piece, R rotate, LMB place, X dismantle). Progress autosaves to localStorage.

Progression: Multitool → Ferrite Drill (mines ferrite) → Plasma Cutter (mines void crystal) →
Crystal Lance → Hive Queen.

`src/sim/` is pure game logic (terrain, items/crafting, vitals, building, save validation) and is
unit-tested; `src/game/` and `src/ui/` are the Three.js scene and DOM HUD.
