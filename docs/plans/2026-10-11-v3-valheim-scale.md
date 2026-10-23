# Voidheim 3 — closing the gap to Valheim's scale

> Open phases 2, 4, 7 and 8 are superseded by `2026-10-23-v4-space-identity.md`.

Status: plan only, nothing built yet. Written 2026-10-11 after v2.0.0.

## Where we honestly stand

v2 copied Valheim's *systems* (gear tiers, stations with extensions, skills, food slots, comfort/rested,
structural support, death caches, five boss rungs, taming, portals). It did not copy Valheim's *amount*.
Valheim is a multi-year studio game; Voidheim is about 8,500 lines. Rough comparison:

| Area | Valheim (approx.) | Voidheim v2 |
|---|---|---|
| Biomes | 7 playable + ocean (Meadows → Ashlands) | 5, no sea |
| Bosses | 7 + minibosses | 5, no minibosses |
| Boss powers | 1 per boss (Forsaken powers) | none |
| Creatures | 60+ | 12 + 5 bosses |
| Items | 400+ | ~63 |
| Gear pieces | 150+ incl. capes, staffs, bows, atgeirs, knives | 32 |
| Building pieces | 250+ across wood / stone / iron / black marble / ashwood | 27, one material look |
| Dungeons | 5 kinds of instanced interiors | none (surface vaults) |
| Travel | raft → karve → longship → drakkar, carts, portals | sled, portals |
| Terrain | dig, raise, level, paved road, cultivate | none |
| Farming | 8+ crops, seeds from wild plants, cultivator | 3 crops on plots |
| Food | ~40 dishes over 3 tiers per biome | 6 meals, 2 cooked meats |
| Potions / meads | fermenter, ~15 meads | antitox gel only |
| Magic | eitr, staffs, Galdr table | none |
| Trader | Haldor, Hildir, Bog Witch, coins, quests | none |
| Events | ~15 raid types | raids by progress, few variants |
| Music | biome, boss and combat themes | none (SFX only) |
| Multiplayer | co-op up to 10, dedicated servers | single-player |

This plan closes most of that gap in shippable steps. Each phase ends with a playable, tagged build.

## Art direction (done, applies to every phase)

The "Riso Nebula" look shipped on 2026-10-11 — see `docs/art-direction.md`: a fixed palette, three-band
toon shading, printed-pattern textures painted in code, a striped sky. Every new biome, creature,
piece and UI panel below takes its colours from `src/game/palette.ts` and its surfaces from
`src/game/patterns.ts`; each new biome gets its own ground pattern and ink pair in the art doc.

## Decisions to make before starting

1. **Sea or no sea.** Sailing is half of Valheim's exploration loop. Voidheim's world is one ring-shaped
   continent. Adding a sea means rewriting world generation into islands across a "drift sea" (liquid
   methane), which resets v2 worlds (characters can carry over, as in v2's migration).
   Recommendation: yes, in phase 2. Without it the world stays small and the later biomes have no
   journey to them.
2. **Multiplayer.** Co-op needs a relay or dedicated server, which means hosting and deployment.
   Recommendation: keep it last (phase 8) and treat it as its own project; every phase before it stays
   single-player but keeps the simulation pure so the server can run it later.

## Phase 1 — Underground and terrain (v3.0) — shipped, see `2026-10-11-v3-phase1-underground.md`

- [x] **1.1 Terrain modification.** A Terraformer tool: dig, raise, level and pave. Height deltas stored
  per 32 m chunk in the save; collisions, nodes and building support read the modified height.
  Acceptance: dig a moat round a base, reload, moat is still there; raids path around it.
- [x] **1.2 Instanced dungeons.** A dungeon is a separate interior scene entered through a door POI.
  Rooms are generated from a hand-made room kit with a seed (corridors, halls, dead ends, a reward room).
  Four kinds: Spore Crypts (forest), Drowned Vaults (marsh, replaces the surface vaults), Ice Caves
  (frost), Hive Tunnels (wastes). Darkness, traps (spore vents, collapsing floors), guard creatures,
  loot chests. Acceptance: each kind generates for 50 seeds with every room reachable (sim test).
- [x] **1.3 Minibosses.** One per dungeon kind guarding the reward room; each drops a unique crafting part
  used by one top-tier recipe of its biome.
- [x] **1.4 Ladder test update.** Dungeon loot and the new gates feed `ladder.test.ts`.

## Phase 2 — Seas and travel (v3.1)

- [ ] **2.1 Island world.** World generation becomes several continents and islands over a drift sea,
  roughly 4× the current area, biomes still ordered by distance from the start. Chunked terrain streaming
  so only nearby chunks hold meshes. Acceptance: 60 fps budget kept on the reference laptop (see 7.4).
- [ ] **2.2 Boats.** Raft (paddle), Skiff (sail, 2 storage slots), Hauler (sail, 6 slots). Wind direction
  from weather; sail angle matters. Hull damage from rocks and sea creatures; repair at a station.
- [ ] **2.3 Sea life.** Drift serpent (sea miniboss), schools of skimmers, a deep-sea threat that ends
  careless crossings. Serpent meat and scales feed a mid-tier recipe.
- [ ] **2.4 Fishing.** Rod, bait per biome, 6 fish, a short reel minigame. Fish are cookable food.
- [ ] **2.5 Carts.** A wheeled cart for land hauling of ore, which portals refuse (the Valheim
  "ore can't teleport" loop).
- [ ] **2.6 Save migration v3 → v4.** Character, skills and inventory carry over; the world regenerates.

## Phase 3 — Economy, food and brewing (v3.2) — shipped

Deviations: the Cooking Pot is a stove extension rather than its own station; farming keeps Grow Plots (no
cultivator) and gains five biome crops, daylight-only growth and frost rules; of the processing stations only
the Kiln and Blast Furnace were built — the loom and windpump wait for the capes and flour they would feed.
Tonic cooldowns are not saved.

- [x] **3.1 Trader.** A wandering salvager drone that lands at one of three seeded spots. Currency:
  data chips found in dungeons and crates. Sells utility (belt for carry weight, sled upgrades, a fishing
  rod, seeds, ammo) and buys treasure items.
- [x] **3.2 Food tiers.** Three foods per biome (health, stamina, balanced), 20 dishes total, so each
  biome makes the previous biome's food obsolete, as in Valheim. Cooking pot station for multi-step meals.
- [x] **3.3 Brewing.** Fermenter station: brew bases from the stove ferment over time into potions.
  At least: minor/medium healing, stamina, frost resistance, poison resistance, fire resistance,
  carry-weight, and a tasty "rest" brew.
- [x] **3.4 Farming depth.** Cultivator tool; plant on cultivated ground anywhere (not only plots);
  6 more crops gated by biome (seeds found in the wild); crops need daylight and die in the frost.
- [x] **3.5 Processing stations.** Kiln (sporewood → carbon), blast furnace for frost/wastes metals,
  spinning loom (fibre → cloth for capes), windpump for flour-like processing.

## Phase 4 — New biomes and bosses (v3.3)

- [ ] **4.1 Fog Rift (Mistlands analogue).** Thick fog, verticality (giant fungus spires, cliffs),
  jump-heavy traversal, ancient machines to loot. Boss: the Rift Mind.
- [ ] **4.2 Molten Rift (Ashlands analogue).** Lava, fire damage, siege-style fortresses of hostile
  scavengers. Boss: the Forgeborn.
- [ ] **4.3 Magic ("flux").** A third resource bar unlocked by Fog Rift food. Staffs: flux bolt,
  shield bubble, summon a drone ally, healing field. A Flux Table station.
- [ ] **4.4 Boss powers.** Each boss trophy placed on a Monolith grants a power (G key, 5 min, 20 min
  cooldown), e.g. Mother: run faster; Elder: chop faster; Leviathan: poison immunity; Wyrm: frost
  immunity; Queen: more stamina regen; plus the two new bosses.
- [ ] **4.5 Trophies.** Creature trophies (already dropped, mostly unused) mount on item stands for
  comfort and display; some are recipe inputs.

## Phase 5 — Building at Valheim scale (v3.4) — shipped as v3.3

Deviations: about 30 structural pieces rather than 60 (no quarter walls, 26°/45° only as shallow/steep roofs);
stands are decorative (they don't hold items yet); the fermenter has no extension; building tools stop at
material tabs and the existing repair mode — no off-grid rotation or piece search.

- [x] **5.1 Material sets.** Composite (current), Sporewood timber, Ironite-reinforced, Crystal glass,
  each with floor/wall/half/quarter/beam/pole/roof 26° and 45°/stairs/door/gate/window — about
  60 new pieces, each set with its own support strength and textures.
- [x] **5.2 Decoration.** Item stands, armour stands, rugs, shelves, chairs, banners per biome, lights
  (torches, braziers, lanterns). Comfort cap rises with new comfort groups.
- [x] **5.3 Station extensions for every station.** Forge, stove and fermenter get their own
  extensions and levels, like Valheim's forge and workbench.
- [x] **5.4 Defences.** Gates, stakewalls, turrets that fire bolts from a magazine, moats (via 1.1).
- [x] **5.5 Building tools.** Snap points beyond the grid (free rotation, beam-to-beam snapping),
  repair mode, and a build-piece search in the hammer menu.

## Phase 6 — Creatures, events and combat (v3.5) — shipped as v3.4

Deviations: new creatures reuse the existing rigs with new sizes and tints; mounts don't carry cargo; there is
no stealth meter on screen (the status line says "crouched"); weapon "secondary attacks" are the heavy
attacks (spear throw, axe cleave, atgeir sweep).

- [x] **6.1 Bestiary to about 35.** Per biome at least: a weak common, a pack hunter, a tough elite,
  a ranged foe, a passive animal; night-only variants; 1–3 star versions (already supported).
- [x] **6.2 Event variety.** ~12 raid types tied to bosses beaten (swarm of skitters, spore cloud,
  stalker pack, husk army, frost storm with ice stalkers, scavenger siege with ladders and rams).
- [x] **6.3 Mounts.** A tameable large grazer per later biome with a saddle: rideable, carries cargo.
- [x] **6.4 Weapon classes.** Knives (fast, backstab bonus), atgeir-style polearm (sweep),
  two-handed axe, crossbow, throwing spear, fists; weapon-specific secondary attacks like Valheim.
- [x] **6.5 Capes and set bonuses.** Capes per biome (frost, poison, speed); armour set bonuses.
- [x] **6.6 Sneak and backstab.** Crouch, a stealth meter, sleeping creatures, ×3 backstab damage.

## Phase 7 — Presentation and polish (v3.6)

- [ ] **7.1 Music.** Ambient tracks per biome and day/night, combat sting, boss themes, menu theme.
  Licensed CC0/CC-BY tracks with credits, or generated in WebAudio.
- [ ] **7.2 Animation.** Skinned models with idle/walk/attack/hit/death for the player and creatures
  instead of rigid parts.
- [ ] **7.3 Visuals.** Biome-specific skies and fog, foliage and grass, shadows tuned per quality
  preset, water/acid/sea shaders.
- [ ] **7.4 Performance.** Target 60 fps at 1280×720 on Intel UHD 620 (today 38–44 fps, about 360 draw
  calls at the crash site). Merge static base pieces into batches, LOD for nodes and creatures,
  frustum and distance culling, a quality preset in settings.
- [ ] **7.5 Controls and accessibility.** Rebindable keys, controller support, text size, colour-blind
  safe status colours, subtitles for HUGIN-7.
- [ ] **7.6 Worlds and characters.** Several characters and several worlds per browser, world seed entry,
  export/import of saves as files.

## Phase 8 — Co-op (v4.0, separate project)

- [ ] **8.1 Authoritative server** running the pure `src/sim` simulation (Node), clients send inputs.
- [ ] **8.2 Sync** of player positions, creatures, building pieces, containers; interest management by chunk.
- [ ] **8.3 Hosting.** Needs an external server and deployment, which needs your sign-off first.

## How each phase is verified

- Unit tests for every pure rule added (as now, in `src/sim`).
- `ladder.test.ts` extended so every new item, boss and gate stays reachable in order.
- A scripted browser run through every new feature, plus one hand-driven keyboard run per phase.
- The frame-rate script (`.playwright-mcp/vh/fps.js`) per phase, budget 60 fps from phase 7 on.
- A playtest by you at the end of each phase: one session on the new content, notes go back into the plan.

## Suggested order and size

1 (L) → 3 (M) → 5 (M) → 6 (L) → 2 (XL, world rewrite) → 4 (L) → 7 (L) → 8 (XL).
Underground first because it adds the most new play per line of code and doesn't break saves;
economy and building next because they deepen the loop already there; the sea comes after the
content it will connect exists. If you want the sea earlier, swap 2 to the front: it is the one
phase that resets worlds, so the earlier the cheaper.
