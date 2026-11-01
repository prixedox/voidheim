# Art prompts for image-to-3D (Gemini → TRELLIS.2)

One prompt makes one image of **one object**. That image becomes a 3D model.

**Workflow**

1. **Image.** Paste the **STYLE** block once at the start of a Gemini chat. Then paste one asset prompt per image.
2. **3D.** Upload the image to TRELLIS.2 (https://huggingface.co/spaces/microsoft/TRELLIS.2), click Generate and export the GLB.
   - TRELLIS.2 is MIT licensed, so commercial use is OK.
3. **Save.** Put the GLB in `~/Downloads` and tell Claude its asset name, e.g. "crawler.glb is in". Claude then:
   - cleans it up in Blender: decimates it to the budget below, fixes scale, origin and facing;
   - splits recolourable parts;
   - rigs and animates it if it moves;
   - exports it into the game.
4. **Bad 3D result?** Fix the image, not the mesh. Regenerate with one of the **Fix-ups** at the bottom.

**What makes a good TRELLIS input**

- **Framing.** One object, centred, filling about 80% of a square frame, nothing cropped.
- **Background.** Plain flat light grey, no floor, no cast shadow, no scenery.
- **Camera.** 3/4 view from slightly above, so the front, one side and the top are all visible.
- **Lighting.** Soft and even, like a studio product shot. Nothing too dark or blown out.
- **Thickness.** No thin parts: antennas, cables, straps, fingers, legs and blades are drawn **chunky and thick**. Thin parts come out broken or melted.
- **Separation.** No gaps you can see through and no floating pieces; parts touch or overlap.
- **Poses.** Characters and creatures stand in a neutral pose with limbs held clear of the body. That makes rigging work.

---

## STYLE (paste first, once)

> You make single-object concept renders that will be converted into 3D game models by an image-to-3D AI. The game is **Outhold**, a stylised sci-fi survival game. A lone pioneer crash-lands on a dusty grey dead moon, mines it, builds a base and factories, and terraforms it into a living world.
>
> **Look**
> - **Soft 3D render**, like a polished stylised game asset in a studio turntable shot.
> - Chunky, readable shapes with softly bevelled edges and slightly exaggerated proportions.
> - Soft PBR materials with light wear: scuffs, grime in the seams, chipped edges.
> - Not flat or vector art, not a drawing, not photoreal, not cartoonish.
>
> **Human technology** is prefab industrial sci-fi:
> - off-white and light-grey panelled shells with visible seams and bolts;
> - charcoal-grey frames;
> - **hazard-orange (#E8731A) trim**;
> - **teal (#3FE0C8) glowing lights and screens**.
>
> **Ancient alien ("Holder") relics** are dark weathered stone and sand-scoured hulls with **red-orange glowing runes**.
>
> **Native creatures** are armoured, insect-like chitin in earthy browns, blue-greys and crimsons, with glowing eyes. The volcanic world's creatures glow with lava; the ice world's are pale and glassy.
>
> **Design principles**
> - **Shape language.** The player, his tech and peaceful animals are rounded, soft and stable. Hostile creatures are angular, spiky and forward-leaning. Bosses add a crown or crest.
> - **Silhouette.** Readable from silhouette alone: big primary shapes first, then medium, then a little small detail.
> - **Contrast.** A muted base with one bright accent per object: orange on tech, glowing eyes on creatures.
>
> **Rules for every image I ask for from now on (they matter for the 3D conversion):**
> - **Exactly one object**, centred, filling about 80% of a **square 1:1** image, fully visible, nothing cropped.
> - **3/4 view from slightly above**, showing front, one side and top.
> - **Plain flat light-grey background**, soft even studio light, **no cast shadow, no floor, no scenery, no text, no labels, no colour swatches**.
> - **No thin parts**: antennas, cables, hoses, straps, fingers, legs, horns and blades are thick and chunky. Nothing see-through, no floating pieces, no loose cloth or hair strands.
> - Characters and creatures stand in a neutral rest pose, limbs held a little away from the body, mouth closed.
>
> Reply "ready" and wait for my object prompts.

---

## Characters

**`player`**
> The player: a human pioneer engineer, male, about 30.
> - **Build and face:** athletic and muscular with broad shoulders, realistic proportions slightly heroic. Face visible with no helmet, short dark hair, light stubble, determined look.
> - **Pose:** relaxed **A-pose**, arms about 30° from the body, hands open with fingers together, legs slightly apart.
> - **Suit:** a fitted work pressure suit of off-white padded armour plates over a charcoal undersuit. Ribbed charcoal elbows and knees, chunky black knee pads, hazard-orange trim along the plate edges and a thick charcoal helmet collar ring around the neck.
> - **Gear:** a chest control unit with a teal screen, a chunky teal-glowing wrist display on the left forearm and a utility belt with pouches.
> - **Pack:** a compact life-support backpack with two short fat tanks joined to it by thick hoses.
> - **Boots and gloves:** chunky grey work boots with orange toe caps and fingerless charcoal gloves.
> - Lightly worn and dusty.

**`player_back`** (optional: a second view of the player helps TRELLIS get the back and backpack right)
> The same player character as in the previous image, identical design, seen in 3/4 view **from behind**, same A-pose.

## Tools (held in the right hand)

**`drill_basic`**
> A chunky handheld mining drill with a thick pistol grip, an orange body with charcoal panels and a short thick steel drill bit. Shown alone, side-on 3/4 view.

**`drill_cobalt`**
> The same handheld mining drill design, bigger, with a blue-steel body and a thick twin drill bit.

**`drill_plasma`**
> An advanced handheld mining drill, sleek: a glowing teal emitter instead of a bit, chunky cooling fins and a white and charcoal body.

## Creatures

**`crawler`**
> Crawler, the common hostile creature: a dog-sized **six-legged** alien insect with a **low body close to the ground — not standing upright**.
> - **Body:** an armoured thorax, a banded three-segment abdomen of overlapping chitin plates and short thick back spines.
> - **Head:** clustered glowing amber eyes and thick hooked mandibles.
> - **Legs:** six **thick, sturdy** two-jointed legs, spread wide.
> - **Colours:** dusty brown chitin, darker joints, amber eyes.

**`stalker`**
> Stalker, a bigger, faster predator: a horse-sized, lean, **mantis-like** insect on **four thick walking legs**.
> - **Front:** two thick raised scythe forelimbs held ready.
> - **Body:** a narrow armoured head with glowing eyes and a long segmented abdomen.
> - **Colours:** blue-grey chitin, pale scythe edges.

**`grazer`**
> Grazer, a peaceful alien herbivore: a deer-sized **four-legged** animal with a deep rounded body.
> - **Head and neck:** a thick neck, a small rounded head with big gentle dark eyes and short swept-back horns, a short mane.
> - **Legs:** thick hoofed legs.
> - **Colours:** sandy hide with darker stripes on the back, pale belly.
> - Cute and calm.

**`boss_queen`**
> Rift Queen, the first boss: a huge **six-legged** insect matriarch, low and wide.
> - **Head:** crowned with swept-back horns and a crest, many glowing red eyes.
> - **Body:** massive thick scythe arms and a long armoured abdomen with tall thick spines.
> - **Colours:** deep crimson chitin, black joints, glowing red-orange eyes and seams.

**`boss_titan`**
> Ember Titan, boss of the volcanic world: a hulking, heavy **six-legged** insect-beast.
> - **Body:** cracked black basalt-like armour plates with glowing lava seams between them.
> - **Head and legs:** a heavy horned head and thick pillar legs.
> - **Colours:** charcoal black plates, molten orange glow.

**`boss_wyrm`**
> Rime Wyrm, boss of the ice world: a long, serpentine insect creature **curled in a loose S on the ground**.
> - **Body:** many short thick legs, translucent icy plates and thick frost crystals along its back.
> - **Head:** narrow and fanged, with glowing pale-blue eyes.
> - **Colours:** pale ice blue and white, deep blue glow.

## Landing site & landmarks

**`crash_pod`**
> The player's escape pod, **standing upright on its base, undamaged**: a two-person conical capsule about 4.5 m tall.
> - **Hull:** a scorched dark heat shield at the base, portholes and orange and charcoal stripes.
> - **Hatch:** an open hatch lit teal from inside, its thick door hanging open.
> - **Details:** four chunky thruster blocks, three thick fins and a short thick broken antenna stub.
> - Heavy re-entry scorching.

**`wreck`**
> An ancient alien wreck of the vanished "Holders": a long derelict ship hull, broken across the middle.
> - **Damage:** thick bent ribs exposed at the break.
> - **Parts:** a dark canopy, swept thick fins (one snapped) and an engine block with three nozzles.
> - **Finish:** sand-scoured, faded, dark weathered hull with faint red-orange rune lines. Slightly alien, not human tech.

**`altar`**
> A boss summoning altar: a tall carved dark basalt obelisk on a stepped plinth, with glowing red-orange rune bands and alien glyphs. Weathered.

**`standing_stone`**
> One weathered, slightly leaning dark basalt standing stone with a faint glowing red rune carved in it.

## Crafting & base

**`fabricator`**
> A sturdy sci-fi workbench: an off-white and charcoal panelled body with drawers and an angled teal screen. On top sit a chunky robotic arm with a thick gripper and a toolbox. Orange trim.

**`smelter`**
> A squat banded furnace on a square plinth: an arched glowing orange mouth, an ore hopper on one shoulder and a thick capped chimney. Charcoal metal with orange trim.

**`machine_miner`**
> A factory machine on a 2 m square footprint: an industrial panelled housing with corner posts, vents and a yellow band, a chunky drill derrick with a thick auger on top.

**`machine_smelter`**
> A factory machine on a 2 m square footprint: an industrial panelled housing with a red band, a thick chimney and a glowing furnace mouth.

**`machine_constructor`**
> A factory machine on a 2 m square footprint: an industrial panelled housing with a blue band and a chunky gantry press on top.

**`machine_assembler`**
> A factory machine on a 2 m square footprint: an industrial panelled housing with a green band, a turret and two thick robot arms.

**`storage_crate`**
> A ribbed, latched sci-fi cargo crate, off-white with charcoal frame and orange trim.

**`solar_panel`**
> A tilted solar panel on a thick braced post, dark blue cells in an off-white frame.

**`battery`**
> A battery bank cabinet, off-white and charcoal, with glowing teal charge strips.

**`wind_turbine`**
> A small wind turbine: a thick tapered tower and three **wide, thick** blades. Off-white with orange tips.

**`landing_pad`**
> An octagonal landing pad, a low thick platform with chunky edge lights and orange hazard markings.

**`rocket`**
> A small cargo rocket standing upright, 3.5 m tall, white with a red nose cone and three thick fins.

**`oxygen_generator`**
> A pressure tank with a glowing teal ring around it, on a squat base. Off-white and charcoal.

**`heater`**
> A hexagonal base with glowing orange coils inside a thick protective cage.

**`vent_stack`**
> A tall braced chimney with thick struts, off-white and charcoal.

**`vegetube`**
> A thick glass tube with a leafy plant growing inside, under a lamp cap, on a base.

**`algae_generator`**
> A thick-framed tank of glowing green water.

**`wall_panel`**
> A modular base wall panel, 2 m wide and 2.6 m tall: light grey prefab panels with seams, bolts and an orange trim line. Shown with some thickness.

**`wall_window`**
> The same modular base wall panel with a thick-framed window.

**`airlock`**
> The same modular base wall panel as a doorway, with a glowing teal membrane filling the opening.

## Vehicles

**`rover`**
> The player's rover: a rugged six-wheeled exploration buggy.
> - **Wheels:** big balloon tyres.
> - **Body:** an open cab with a **thick** roll cage and a cargo bed.
> - **Lights:** headlights and a roof light bar.
> - **Finish:** worn off-white industrial paint with orange accents.

**`small_ship`**
> A small chunky spaceship built Space Engineers style from armour blocks.
> - **Front and sides:** a cockpit with a glass canopy, two thrusters with bell nozzles and landing gear.
> - **Finish:** off-white and charcoal with orange trim.

## Environment (lower priority)

**`boulder`**
> A single large moon boulder, grey, rounded and cracked.

**`ore_deposit`**
> A rock outcrop with rusty orange iron-ore veins.

**`crystal_cluster`**
> A cluster of thick pale-blue crystals growing from a rock base.

**`alien_tree`**
> A stylised alien tree with a twisted thick trunk and a rounded canopy.

---

## Fix-ups (reply in the same Gemini chat when an image is off)

- **Several objects or a sheet:** "Only one object, a single 3/4 view, square image, plain grey background, nothing else."
- **Looks flat or drawn:** "Make it a soft 3D render, like a stylised game asset product shot, not a drawing."
- **Thin parts:** "Make the [antenna / legs / straps] much thicker and chunkier."
- **Cropped or too small:** "Show the whole object, centred, filling most of the frame."
- **Shadow or floor:** "Remove the floor and cast shadow; plain flat background only."
- **Creature stands upright:** "It walks on all [six / four] legs with its body low to the ground, not standing upright."
