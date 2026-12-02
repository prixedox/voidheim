# Art direction: colour is air

Outhold is about one feeling: **you are alive only as far as your air reaches.** The planet is the enemy, air
is the clock, and terraforming is the slow work of making the planet stop killing you. The look carries that
feeling directly, so the game is recognisable from a single screenshot.

(Earlier looks, retired: the "Riso Nebula" flat print, 2026-10-23, read as childish; the grounded
photo-real look of the web version and v12, 2026-12-02, cost too much per asset and never reached photoreal
from scripted models.)

## The idea

1. **The dead world is grey.** Away from air, everything is drained to a cool grey, with a trace of its colour.
   It is a dead place, and it looks like one.
2. **Colour is where air is.** Round the pod, an oxygen generator or a relay, the world comes back into full
   colour, and a faint mint line on the ground marks where the air ends. Your helmet carries a small bubble of
   colour with you; it shrinks as your suit runs down. At a glance you know how safe you are.
3. **What matters keeps its colour.** Strong accent inks stand out of the grey everywhere: oxygen mint,
   signal orange, lava, glowing ore and crystals, beacons. In a grey world, colour means value or danger.
4. **Terraforming paints the planet.** Each stage gives the whole world more of its colour back
   (Breath.world_colour), until a breathable world is in full colour from horizon to horizon. Progress is
   something you see, not a number.

Every relay you build pushes colour out into the grey. The base glows with colour while the generator has
power, and goes grey when it fails. The player paints the planet back to life.

## Low poly, flat facets

The world is built from big, clear shapes; detail is in the silhouette and the colour, not in the texture.

- **Every face is one facet of colour.** Models are shaded flat (`tools/blender/kit.py` export, and the
  `surface`, `hull`, `plants` and terrain shaders all light each face flat). No normal maps, no bump, no
  photo textures, no fine noise.
- **Coarse primitives.** Cylinders and lathes 5–12 segments round, spheres about 10×6, icospheres at 2
  subdivisions, at most one subdivision on soft shapes, no bevels (`kit.coarse`). The pilot is about 4,000
  triangles, painted in 10 flat colours (`pilot_scan.py`).
- **Tone per facet.** Neighbouring facets differ a little in tone (a hash of the face's normal), so a shape
  reads without textures. The ground has a tone per triangle, rock on the steep faces and paler bands in height,
  all with hard edges.
- **Baked shade.** A model's vertex colours (red) still darken its crevices; that is the only occlusion.
- **Glow means something.** Emission is for ores, crystals, eyes, oxygen, lava and beacons; bloom picks it up.

## Light and air

- **Hard light.** One sun, hard-edged shadows, no SSAO, SSIL or volumetric fog at any quality level. Plain
  distance fog takes the horizon's colour so distance melts into the sky.
- **The sky sets the mood** per world (`game/sky.gd` WORLD_LOOKS); the grey-out pass drains it with the rest
  of the dead world, and terraforming brings its colour back with the ground.

## Budgets

- Low poly keeps draw cost low: aim for 60 fps on Medium on an Intel UHD 620 at 1280×720, and playable on
  llvmpipe for captures.
- A new prop is a short `kit.py` script: boxes, coarse cylinders and lathes, a material per slot. If it takes
  more than an hour, it is too detailed.

## Where it lives

- `sim/breath.gd`: the colour-is-air rules (radii, dead colour, world colour from terraforming).
- `game/breath.gdshader`, `game/breath_fx.gd`: the screen pass that drains the view away from air.
- `tools/blender/kit.py`: coarse primitives and the flat export every model goes through.
- `game/surface.gdshader`, `game/hull.gdshader`, `game/plants.gdshader`, `game/terrain/terrain.gdshader`:
  flat facets.

## Palette

The accent inks (mint oxygen, signal orange, crystal violet, acid green) are the only fully saturated colours;
they are what survives the grey. Surfaces stay muted, so that colour, when it arrives, means air.
