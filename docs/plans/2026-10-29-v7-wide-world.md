# Outhold v7: a wide world

Self-directed (you asked for Valheim size, graphics and animation, and left the choices to me). Each step
ships on its own branch and merges as a version once its checks pass.

## Where it stands

The surface is 0.84 km across (radius 420 m). Valheim's is about 20 km. Ours is drawn as one terrain mesh
sampled whole at load, which can't grow: at a 1.6 km radius it would be a million vertices and seconds of
loading.

## Steps

1. **Streamed terrain** (done, 7.0.0-a). Square tiles around you, built in a Web Worker from the pure terrain functions,
   finer near you and coarser far away (four levels), with skirts to hide the seams between levels and
   normals from the height field so tiles meet without lighting seams. Terrain edits rebuild their tiles.
   Same world, same look; it's the foundation for the rest.
2. **A world size per save** (done, 7.0.0-b). Saves record their size; existing worlds keep theirs, so no save breaks.
   Generation (regions, resources, sites, exploration, edits, the map) reads the size of the world loaded.
3. **New worlds at about 1.6 km radius** (done, 7.0.0-b) (14× the area): regions, resources and sites spread to fill it,
   with farther, harder land toward the edge. The dungeon pockets (x ≥ 3000) and the station stay where
   they are.
4. **A map that zooms and pans** (done, 7.0.0-c) for the larger world, and fast travel that stays earned (teleport pads).
5. **More of the world worth crossing:** a shoreline sea with waves on the moon's lowest ground, and two
   more regions between the ones there are.
6. **Look:** clouds and cloud shadows, water, denser and more varied fungal forests at a distance (impostor
   cards), and the rest of what playing it shows.
7. **Animation:** what playing it shows next.

Every step keeps saves and keeps Low at 60 fps on the UHD 620 (measured with `scripts/perf.mjs`).

## Notes

- **7.0.0-b.** A world's size comes from its seed: seeds from 2 000 000 000 up are wide (1.6 km), every
  older seed stays classic (420 m) with the same land as before. The edit, explore and tile grids now span
  ±1.7 km; v9 saves' edits and explored map move onto them when loaded (save v10, explored packed eight
  cells a byte). New worlds from the menu are wide, and the list says which kind each is. A wide world has
  about 61 000 resource nodes and 314 sites (seven times a classic world's, three salvagers, relays still
  two per Apex); lairs spread with the world. It loads in 6 to 9 s here, against about 5 s for a classic
  one: every site is built at load, which is the next thing to make lazy. The map shows the whole wide
  world, so explored ground is a speck on it until the map zooms (step 4).
- **7.0.0-c.** The map zooms about the cursor (wheel) from the whole world down to 120 m across, pans by
  dragging, opens centred on you, and has a scale bar. Detail comes in 128 px tiles drawn in a worker as
  you zoom; the coarse whole-world image shows until they arrive. Clicks still pin.
- **7.0.0-d.** Clouds: a dome-curved layer drifting with the wind, its cover following the weather, and its
  shadows sliding over the ground (the terrain reads the same noise along the sun's ray).
- **7.0.0-e.** Wide worlds' forests are woods: about 42 000 more spore trees and mushrooms (one to 40 m² of
  forest), appended after the other nodes so saved references to them don't move; mushrooms have a
  third-of-the-segments far model. Load placement fixed: nodes were checked against every site (60 million
  distance tests); a 32 m bucket grid made that 3 to 4 times faster. The wide forest measures Low 63 fps at
  61 % scale, Medium 49 at 60 %, High 29 (`scripts/perf.mjs` now has that scene).
- **7.0.0-f.** Trees beyond 140 m are cards: a picture of each kind of tree baked once from its real parts,
  turned to face you and dimmed with the day. The wide forest went from Low 63 fps at 61 % scale to 79 at
  76 %, High from 29 to 39.
- **7.0.0-g.** Far ground no longer shows its texture's grid: the terrain's mip bias grows from 30 m to 260 m,
  so distant land keeps its colour and loses the repeating pattern (seen from a hilltop it read as a grid).
- **7.0.0-h.** Wide worlds build in about 3 s (from 5 to 6): sites keep their colliders and spots from the
  start but build their looks the first time you come within view distance, and resource nodes find their
  ground height (and rocks their tint) only once drawn or touched.
- **7.0.0-i/j.** Roof panels overhang as eaves with a fascia board. New gable panels (composite, plank,
  ironite; unlocked with the roofs) stand on a wall and close a roof's end, rising the way they face.
