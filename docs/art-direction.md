# Art direction: Riso Nebula

Voidheim borrows Valheim's systems, not its look. Valheim is muted, earthy and painterly-realistic.
Voidheim looks like a **risograph-printed sci-fi poster**: a short list of flat, saturated inks, hard
light bands, printed patterns instead of photo textures, and a sky printed in stripes.

## Rules

1. **Only palette inks.** Every colour comes from `src/game/palette.ts` (and the matching CSS
   variables in `src/style.css`). No ad-hoc hex values.
2. **Three light bands.** All lit materials are toon materials with the three-step `TOON_STEPS` ramp.
   Shadows are tinted violet by the hemisphere light's ground ink, never grey.
3. **Printed surfaces.** Textures are near-white "paper" with dark "ink" patterns, painted in code from
   `src/game/patterns.ts`, and tinted by the material's ink. Every pattern tiles seamlessly
   (unit-tested).
4. **Glow means something.** Emissive ink is reserved for things you can interact with or that can
   hurt you: ores, crystals, eyes, oxygen, fire, acid, beacons.
5. **Misprint.** UI boxes get a hard magenta offset shadow, like a misregistered second ink pass;
   the title gets both a magenta and a mint offset.

## Palette

| Ink | Hex | Used for |
|---|---|---|
| night | `#0b0a1c` | night sky, UI background, unexplored map |
| ink | `#15112b` | darkest props, obsidian, creature silhouettes |
| plum | `#2e2257` | machines and frames, forest lowland, dusk zenith |
| violet | `#5a3fa0` | day zenith, forest highland, the Elder's trunk, shadow tint |
| lavender | `#9b87f5` | fungal stalks, sporewood timber, muted UI text |
| slate | `#8c90b5` | plains rocks, ironite gear, floor plate |
| peach | `#ffb49a` | day horizon and fog, hide gear, sun-side fill light |
| coral | `#ff6b5b` | dusk horizon, plains mushroom caps |
| alarm | `#ff3b5c` | health, damage warnings, hostile eyes |
| signal | `#ff9f1c` | suit trim, hazard stripes, fire, UI accent |
| sun | `#ffd23f` | the sun disc, stamina, star badges, caches |
| cream | `#f4ebdc` | the suit, hull walls, UI text |
| bone | `#e3d3b5` | altars, bones, spikes |
| mint | `#3ff5c0` | oxygen, screens, spires, friendly glow |
| acid | `#c9f24b` | acid pools, spores, toxic clouds |
| teal | `#1f6e6b` | plains lowland, marsh highland, leaves |
| sage | `#6fa58c` | plains highland, marsh creatures |
| ochre | `#e6a55a` | wastes highland, duralloy gear |
| rust | `#b44f2c` | wastes lowland, salvage, ruins |
| ice | `#cfeaff` | frost highland, argentite, the wyrm |
| glacier | `#7a93e0` | frost lowland, ice-creature eyes |
| crystal | `#c47bff` | void crystal, portals, the Hive Queen |
| magenta | `#f2479a` | spore-forest caps, the misprint shadow, the Elder |

## Biomes

| Biome | Ground inks (low → high) | Ground pattern | Accent |
|---|---|---|---|
| Drift Plains | teal → sage | topographic contour lines | coral mushroom caps |
| Spore Forest | plum → violet | halftone spore dots and mycelium veins | magenta canopy |
| Acid Marsh | ink → teal | concentric ripple rings | acid pools |
| Frost Peaks | glacier → ice | flat ice facets with seams | ice-blue glows |
| Shard Wastes | rust → ochre | cracked crust plates with sand speckle | crystal spires |

## Sky

A dome with a zenith-to-horizon gradient cut into nine flat stripes, with a hard-edged sun disc.
It moves from day (violet over peach) through dusk (plum over coral) to night (night over plum).
Fog always takes the horizon ink, so distant land dissolves into the print.
