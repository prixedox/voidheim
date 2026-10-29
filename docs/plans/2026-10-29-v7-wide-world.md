# Outhold v7: a wide world

Self-directed (you asked for Valheim size, graphics and animation, and left the choices to me). Each step
ships on its own branch and merges as a version once its checks pass.

## Where it stands

The surface is 0.84 km across (radius 420 m). Valheim's is about 20 km. Ours is drawn as one terrain mesh
sampled whole at load, which can't grow: at a 1.6 km radius it would be a million vertices and seconds of
loading.

## Steps

1. **Streamed terrain** (done in 7.0.0-a).** Square tiles around you, built in a Web Worker from the pure terrain functions,
   finer near you and coarser far away (four levels), with skirts to hide the seams between levels and
   normals from the height field so tiles meet without lighting seams. Terrain edits rebuild their tiles.
   Same world, same look; it's the foundation for the rest.
2. **A world size per save.** Saves record their size; existing worlds keep theirs, so no save breaks.
   Generation (regions, resources, sites, exploration, edits, the map) reads the size of the world loaded.
3. **New worlds at about 1.6 km radius** (14× the area): regions, resources and sites spread to fill it,
   with farther, harder land toward the edge. The dungeon pockets (x ≥ 3000) and the station stay where
   they are.
4. **A map that zooms and pans** for the larger world, and fast travel that stays earned (teleport pads).
5. **More of the world worth crossing:** a shoreline sea with waves on the moon's lowest ground, and two
   more regions between the ones there are.
6. **Look:** clouds and cloud shadows, water, denser and more varied fungal forests at a distance (impostor
   cards), and the rest of what playing it shows.
7. **Animation:** what playing it shows next.

Every step keeps saves and keeps Low at 60 fps on the UHD 620 (measured with `scripts/perf.mjs`).
