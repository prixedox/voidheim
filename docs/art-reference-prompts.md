# Art reference prompts (Gemini / Nano Banana)

Reference sheets for modelling every important asset in Blender. Generate one image per prompt.

**How to use**

1. Paste the **STYLE** block once at the start of the Gemini chat. Every later prompt is short and leans on it.
2. Then paste the asset prompts one by one. If an image drifts off-style, reply: "Same asset, follow the STYLE rules strictly: orthographic, plain grey background, all views same scale."
3. Save each image as `art_refs/<file name>.png` in the repo root (the names are given below), then tell Claude "refs are in".

---

## STYLE (paste first, once)

> You are making 3D-modelling reference sheets for a stylised sci-fi survival game called **Outhold**: a lone pioneer crash-lands on a dusty grey dead moon, mines it, builds a base and factories, and terraforms it step by step into a living blue-sky world with lakes and plants. Art direction: **stylised semi-realism** — clean, chunky, readable shapes with softly bevelled edges, slightly exaggerated proportions, soft PBR materials with light wear (scuffs, grime in the seams, chipped edges), never cartoonish and never photoreal.
>
> Human technology is **prefab industrial sci-fi**: off-white and light-grey panelled shells with visible seams and bolts, charcoal-grey metal frames and pipes, **hazard orange (#E8731A) trim stripes**, and **teal (#3FE0C8) glowing lights and screens**. Ancient alien ("Holder") relics are dark weathered stone and sand-scoured hulls with **red-orange glowing runes**. Native creatures are armoured insect-like chitin in earthy browns, blue-greys and crimsons with glowing eyes; the volcanic world's creatures glow with lava, the ice world's are pale and glassy.
>
> Design principles, apply them to everything:
> - **Shape language tells friend from foe at a glance**: the player, his tech and peaceful animals are built from rounded, soft, stable shapes; hostile creatures from sharp, angular, spiky, forward-leaning shapes; bosses add a crown or crest and a silhouette readable from 50 m.
> - **Readable at a distance**: every object must be recognisable from its silhouette alone; big primary shapes, then medium, then small detail (about 60 / 30 / 10). Proportions pushed ~15% (bigger hands, boots, shoulders, heads of creatures) for clarity.
> - **Value contrast before colour**: a muted, desaturated base with one bright accent per object (orange on tech, glowing eyes on creatures), so the important part pops. Friendly = warm accents; danger = hot red/orange glow or cold violet.
> - Friendly creatures get soft "cute" cues (big eyes, rounded heads, short muzzles); hostile ones hide their eyes in shadowed sockets and show teeth, mandibles and blades.
>
> Rules for **every** image I ask for from now on:
> - A **model reference sheet**: the same object shown in **orthographic views** — front, side, back and three-quarter — side by side in one image, **all at exactly the same scale**, aligned on one ground line.
> - **Plain flat light-grey background**, soft even studio light, no cast shadows, no scenery, no props unless asked.
> - The whole object fully visible in every view, nothing cropped, **no perspective distortion**.
> - Characters stand in a relaxed **A-pose** (arms about 30° from the body, hands open, legs slightly apart), neutral expression.
> - Clear, clean silhouettes and big readable forms suitable for a game model of about 10–20k triangles. Show material differences clearly (leather vs metal vs fabric).
> - Under the views, a small row of **colour swatches** for the main materials.
> - No text except the short view labels (FRONT / SIDE / BACK / 3/4).
> - Wide 16:9 image.
>
> Reply "ready" and wait for my asset prompts.

---

## Characters

**`player.png`**
> Reference sheet: **the player character, a human pioneer engineer**, male, about 30, athletic and clearly muscular (broad shoulders, strong arms and chest), realistic human proportions (7.5 heads tall), face visible — no helmet on, short dark hair, light stubble, determined look. He wears a **fitted work pressure suit** that matches the game's tech: off-white and light-grey padded panels over a charcoal flexible undersuit, ribbed charcoal joints at elbows and knees, **hazard-orange trim stripes** on shoulders and thighs, a low **helmet collar ring** around the neck (the helmet is stowed), a compact life-support backpack with two small tanks, a **teal-glowing wrist screen** on the left forearm, a chest control unit with small teal lights, a utility belt with pouches, sturdy grey work boots with orange toe caps and fingerless charcoal gloves. Sleeves fitted enough that his arm and shoulder muscles show through. Lightly worn and dusty.

**`player_tools.png`**
> Reference sheet of the player's **hand tools**, each shown side and top view, at the same scale, on one sheet: 1) basic **hand drill** — a chunky handheld mining drill with a pistol grip, an orange body and a short steel drill bit; 2) **cobalt drill** — the same layout, bigger, blue-steel body, a twin bit; 3) **plasma drill** — a sleek, advanced version with a glowing teal emitter instead of a bit, and cooling fins.

## Creatures

**`crawler.png`**
> Reference sheet: **Crawler**, the common hostile creature — a dog-sized six-legged alien insect. A low armoured thorax, a banded three-segment abdomen of overlapping chitin plates, short back spines, a head with clustered glowing amber eyes and hooked mandibles, thin spiny legs with two joints. Colours: dusty brown chitin, darker underside and joints, amber eyes.

**`stalker.png`**
> Reference sheet: **Stalker**, a bigger, faster predator — a longer, leaner six-legged insect (the size of a horse), mantis-like, with two raised scythe forelimbs held ready to strike, a narrow armoured head with glowing eyes, a long segmented abdomen, four walking legs. Colours: blue-grey chitin, pale scythe edges.

**`grazer.png`**
> Reference sheet: **Grazer**, a peaceful alien herbivore — a deer-sized four-legged animal with a deep rounded body, a long neck, a small head with gentle dark eyes, swept-back horns, a short mane along the neck and tough hoofed legs. Colours: sandy hide with darker stripes on the back, pale belly.

**`boss_queen.png`**
> Reference sheet: **Rift Queen**, the first boss — a huge insect matriarch (3× the size of a Stalker): a crowned head with swept-back horns and a crest, many glowing red eyes, massive scythe arms, a long armoured abdomen with tall spines, six thick legs. Colours: deep crimson chitin, black joints, glowing red-orange eyes and seams.

**`boss_titan.png`**
> Reference sheet: **Ember Titan**, the boss of the volcanic world — a hulking armoured insect-beast with cracked black basalt-like plates, glowing lava seams between them, a heavy horned head and thick pillar legs. Colours: charcoal black plates, molten orange glow.

**`boss_wyrm.png`**
> Reference sheet: **Rime Wyrm**, the boss of the ice world — a long, serpentine many-legged insect creature with translucent icy plates, frost crystals growing along its back, a narrow fanged head and glowing pale-blue eyes. Colours: pale ice blue and white, deep blue glow.

## Landing site & landmarks

**`crash_pod.png`**
> Reference sheet: **the player's crashed escape pod** — a two-person capsule (about 4.5 m long, 2.6 m wide), shown upright and undamaged in the views so it can be modelled; add one small extra view of it crashed on its side. A conical hull with a scorched heat shield, a lit open hatch with the door hanging, portholes, thruster blocks, fins (one bent), a snapped antenna, orange and dark stripes, heavy re-entry scorching.

**`wreck.png`**
> Reference sheet: **an ancient alien wreck** (of the vanished "Holders" civilisation) — a long derelict ship hull about 12 m long, broken across the middle with bent ribs exposed, a dark canopy, swept fins (one snapped), an engine block with three nozzles. Sand-scoured, faded, old, slightly alien-styled, not human tech.

**`altar.png`**
> Reference sheet: **a boss summoning altar** — a tall carved stone obelisk on a stepped plinth, with glowing red rune bands and alien glyphs, surrounded by a ring of seven weathered, leaning standing stones. Dark basalt stone, red-orange glow. Show the obelisk alone in the views, plus one top view of the whole ring.

## Crafting & base

**`stations.png`**
> Reference sheet, two objects at the same scale: 1) **Fabricator** — a sturdy sci-fi workbench with drawers, an angled teal screen, a small robotic arm with a gripper, tools and a toolbox on top; 2) **Smelter** — a squat banded furnace on a plinth with an arched glowing mouth, an ore hopper and a capped chimney.

**`factory_machines.png`**
> Reference sheet, five factory machines on one sheet, each on the same 2 m square footprint, each with its own colour band: 1) **Miner** (yellow band) — a housing with a drill derrick and auger on top; 2) **Smelter** (red band) — a housing with a chimney and a glowing furnace mouth; 3) **Constructor** (blue band) — a housing with a gantry press on top; 4) **Assembler** (green band) — a housing with a turret and two robot arms; 5) **Storage crate** — a ribbed, latched cargo crate. Shared style: an industrial panelled housing with corner posts, vents, pipes, a hatch on the output side.

**`power.png`**
> Reference sheet of power buildings at the same scale: 1) a **solar panel** on a braced post, tilted; 2) a **battery bank** cabinet with glowing charge strips; 3) a **wind turbine** (7 m tower, three blades); 4) a **landing pad** (octagonal, edge lights) with a small **cargo rocket** (3.5 m tall, white with a red nose) standing on it.

**`habitat_devices.png`**
> Reference sheet of terraforming devices at the same scale: 1) **Oxygen generator** — a pressure tank with a glowing teal ring; 2) **Heater** — a hexagonal base with glowing orange coils in a cage; 3) **Vent stack** — a tall braced chimney; 4) **Vegetube** — a glass tube with a plant growing inside under a lamp cap; 5) **Algae generator** — a framed tank of glowing green water.

**`base_kit.png`**
> Reference sheet of **modular base building pieces**, each exactly 2 m wide and 2.6 m tall, snapping on a grid: a floor tile, a solid wall panel, a wall with a window, an airlock doorway with a glowing membrane, a roof tile with a ceiling lamp, and a corner piece. Prefab sci-fi habitat look: light grey panels, seams and bolts, orange trim lines, slightly worn.

## Vehicles

**`ship_blocks.png`**
> Reference sheet of **spaceship building blocks** (Space Engineers style), each a 2.5 m cube unless noted, all at the same scale: armour block, cockpit with a glass canopy, thruster (bell nozzle), ion thruster (glowing blue), gyroscope, battery, reactor, cargo container, hydrogen tank, wheel, connector, landing gear. Plus one example small ship assembled from them.

**`rover.png`**
> Reference sheet: **the player's rover** — a rugged 6-wheeled exploration buggy for one or two people, open cab with a roll cage, big balloon tyres on long-travel suspension, a cargo bed, headlights and a roof light bar. Worn industrial paint, orange accents.

## Environment (optional, lower priority)

**`terrain_props.png`**
> Reference sheet of environment props at the same scale: three boulder shapes, an iron-ore deposit (rock with rusty veins), a crystal cluster, a small alien shrub, an alien tree (stylised, twisted trunk), a tuft of grass. Moon-dust greys and browns, rusty orange ore, pale blue crystals.
