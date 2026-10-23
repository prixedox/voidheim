# Art direction: grounded alien survival

Voidheim aims for readable, grounded survival on an alien moon: real-looking ground, soft sky light, hazy distance,
animated creatures, and props that sit in the world rather than float on it. The alien part comes from tint
and shape (violet forests, giant fungi, glowing ores), not from cartoon colours.

(The earlier "Riso Nebula" flat-print style was retired on 2026-10-23: it read as childish.)

## Rules

1. **Physically based everything.** Materials are `MeshStandardMaterial` with albedo, normal and
   AO/roughness/metalness maps. Lighting comes from the sun plus image-based light from the sky
   (a PMREM environment map rebuilt every two seconds as the sun moves).
2. **Photo textures, gently tinted.** Ground and props use CC0 Poly Haven scans. Biomes tint them a little
   (violet forest, ochre wastes) — never a flat colour over the top.
3. **Real models.** Creatures and the pilot are CC0 Quaternius rigs with real animation clips; rocks and plants
   are reduced Poly Haven photoscans (150–1200 triangles, detail carried by the normal map).
4. **Glow means something.** Emissive is for ores, crystals, eyes, oxygen, acid and beacons. Bloom picks it up.
5. **The sky sets the mood.** A Preetham sky gives sunrise, day, dusk and night; fog takes the horizon's
   colour so distance melts into the sky.

## Sky and ground cover

- The planet is a moon of a ringed gas giant (`src/game/sky.ts`). The giant, its rings and the two moons are
  lit by the sun's direction in their own shaders, wash out by day and stand out at night. The big moon crosses
  the sun every fifth day at noon; the eclipse darkens sky, fog and light together and brings out the stars.
- Auroras ripple at night, strongest over the Frost Peaks and the void edge.
- Ground cover is alien, not grass: ribbon blades tinted per biome (teal plains, violet forest, amber marsh)
  whose tips glow after dark, and crystal-shard clusters in the cold and barren biomes.
- The HUD reads as a suit display: telemetry on helmet glass, corner brackets, segmented bars, and ORRA's tips
  stamped as log entries.

## Motion

- The pilot uses every clip the rig has: armed and gun stances, strafing and backing off while blocking,
  left/right jabs and a kick bare-handed, a gun shot, two hit reactions, and a reach for using things.
- A procedural layer (`src/game/pose.ts`) adds what the clips lack: crouching (the body lowers onto planted
  IK feet), bending down to pick things up, a dip on hard landings, and the head turning toward the camera.
- Things break instead of vanishing (`src/game/fx.ts`): felled trees topple away from you and thud down,
  rocks and veins burst into chips, building pieces tip, drop and sink in dust, new pieces pop into place,
  picked plants fly into your hand, and hits throw chips or blood.

## Budgets (Intel UHD 620, 1280×720)

- About 0.7 M triangles in view, about 400 draw calls, about 32 fps with bloom.
- Grass: one triangle per blade, 1.1 clumps/m² in a 5×5 ring of 24 m cells, half density on the outer ring.
- Screen-space AO was tried and dropped: it alone cost about 25 fps on this GPU.

## Palette

`src/game/palette.ts` still names the accent inks used for glows, beacons, UI and map markers (mint oxygen,
signal orange, crystal violet, acid green…). Surfaces get their colour from textures, not from the palette.
