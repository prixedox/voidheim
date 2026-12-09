# Pacing: how long a first run takes, by the tables

v11 A2. Hand-play can't be automated, but the economy can be measured. `godot/sim/pacing.gd` (`Pacing`)
walks a player up the goal ladder (`Goals.LIST`), with the milestone tiers, gear tiers, worlds and Beacon
phases slotted in where they are first needed (`Pacing.ORDER`), and times every step from the real tables:
`Recipes`, `VoidBuild.PIECES`, `Ship.BLOCKS`, `Milestones.TIERS`, `Beacon.PHASES`, `Nodes` hit points and
yields against `Gear` drill damage, `Factory.MACHINES` rates, and `Terraform` stages and machine rates.

Print the report with:

```
godot --headless --path godot --script res://tools/pacing.gd
```

`tests/test_pacing.gd` pins it: every goal, milestone tier, Beacon phase and stage is reached, steps run in
order, the air is breathable after the first trip, and no step falls outside its band (`Pacing.BANDS`):
goals 20 s to 8 h, milestone tiers 5 min to 4 h, gear tiers 30 s to 3 h, Beacon phases 20 min to 6 h, stage
gaps 1 min to 10 h, the whole run 12 to 75 h.

## How it works, and what it assumes

Every assumption is a named constant in `Pacing`, documented there. In short:

- **By hand** (before the first factory, and for anything no built machine or miner can make): each raw
  item costs a walk to a deposit (`SEEK_SECONDS` 20 s) plus the swings to break it (hit points over the
  best drill's damage, one swing per `VoidCombat.COMBO_COOLDOWN[0]`), over its average yield. Hunted items
  cost `HUNT_SECONDS` 45 s a kill; crops, fish and scrap `FORAGE_SECONDS` 30 s each. A hand craft costs
  `CRAFT_SECONDS` 1 s, placing a piece `PLACE_SECONDS` 6 s.
- **By the factory**: the fleet a player is assumed to run at each milestone tier (`Pacing.FLEET`, from 3
  miners, 2 smelters and a constructor up to 22 miners and 30 crafting machines at Packaging). Miners give
  one item per their `seconds`; machines run at their rate; the slowest of miners and each machine kind is
  the step's time, run beside the hand work. Ores off Outhold come by hand until cargo flies. Nothing is
  stockpiled ahead, and the fleet's own build cost, belts (`BELTS_PER_MACHINE` 4) and power (solar at half
  its peak, then geothermal from Shipping, fission from Deep Mining) are paid when it is built.
- **Terraforming** runs on the same clock: the machines built so far raise the TI while the player works;
  each machine kind is built (`TF_FLEET`, 4 to 8 of each, with power) as soon as its stage opens and its
  bill can be paid. Goals met by the planet (Blue Sky, Grass, Breathable) don't stop the player.
- **Not measured, assumed** (`WORLD_*`): each new world costs a trip (10 min), scouting (2 h), its two
  vaults (20 min each) and its guardian (45 min). These are 15.9 h of the run and are reported apart.
- **Upkeep and the farm** (v11 pacing round): the farm (12 planters and a galley) stands once the first
  ship flies, and a crop then costs `FARM_SECONDS` 6 s; from the first guardian on the player cooks
  `MEALS_PER_HOUR` 4 meals an hour (field food, then galley food) and feeds every fission plant its rods,
  paid at each step for the hours since the last. Each gear tier's drill, blade and suit are upgraded to
  level `UPGRADE_TO` 3. The ship drill is fitted with cargo flights and grinds ore off Outhold at
  `SHIP_DRILL_SHARE` 0.6 of the time by hand. A world's scouting comes in `WORLD_LEGS` 4 trips, home between
  them, so machines a stage opened meanwhile are built then.
- **Left out**: deaths, detours, building a home for its own sake, ships beyond the first. The model is a
  floor on the economy, not a forecast.

## The report (v11 pacing round, 2026-12-01)

Times are hours into the run when the step is met; work is the minutes the step itself took.

| Step | Met at (h) | Work (min) |
|---|---:|---:|
| goal Mine stone and iron ore | 0.0 | 1 |
| goal Set down a fabricator | 0.0 | 1 |
| goal Smelt an iron ingot | 0.1 | 3 |
| goal Build an oxygen generator in a room | 0.3 | 15 |
| gear Gear tier 1 | 0.5 | 10 |
| build Heater | 0.7 | 14 |
| goal Start warming the moon | 0.7 | 14 |
| stage Thin Haze | 0.8 | 46 |
| stage Blue Sky | 1.1 | 18 |
| goal Reach Blue Sky | 1.1 | 0 |
| goal Automate: miner, belt and smelter | 1.5 | 47 |
| build Pressure Vent | 1.6 | 8 |
| build Algae Generator | 1.7 | 6 |
| goal Power the factory | 1.8 | 1 |
| stage Ice Thaw | 1.8 | 43 |
| tier Logistics | 1.9 | 7 |
| tier Assembly | 2.0 | 8 |
| stage First Rain | 2.5 | 40 |
| goal Defeat a guardian | 2.7 | 45 |
| gear Gear tier 2 | 2.8 | 2 |
| build Heater Mk II | 3.0 | 15 |
| tier Throughput | 3.1 | 5 |
| goal Build a ship that flies | 3.2 | 7 |
| build Farm and galley | 3.3 | 2 |
| stage Lakes | 3.3 | 50 |
| goal Fly to another world | 3.4 | 10 |
| build Pressure Vent Mk II | 3.7 | 16 |
| stage Moss | 3.9 | 39 |
| build Vegetube | 4.6 | 2 |
| stage Grass | 4.9 | 58 |
| goal Grow grass | 4.9 | 0 |
| stage Trees | 6.9 | 122 |
| world Cinder | 7.3 | 215 |
| build Fusion Heater | 7.8 | 27 |
| build Tree Spreader | 7.8 | 4 |
| stage Breathable Air | 9.1 | 127 |
| goal Make the air breathable | 9.1 | 0 |
| build Heater Mk III | 10.8 | 66 |
| stage Flowers | 11.1 | 125 |
| build Vent Mk III | 11.7 | 57 |
| build Biodome | 11.9 | 15 |
| stage Insects | 12.0 | 52 |
| stage Fish | 12.6 | 37 |
| build Insect Hive | 13.0 | 13 |
| stage Animals | 13.3 | 39 |
| build Fish Farm | 13.5 | 28 |
| build Animal Feeder | 14.0 | 32 |
| stage Living World | 14.2 | 53 |
| world Rime | 14.9 | 215 |
| gear Gear tier 3 | 15.3 | 18 |
| tier Shipping | 15.5 | 15 |
| goal Send cargo by rocket | 15.7 | 9 |
| tier Heavy Industry | 16.7 | 60 |
| tier Deep Mining | 17.0 | 20 |
| world Verdance | 20.6 | 215 |
| gear Gear tier 4 | 20.6 | 1 |
| world Shard Belt | 24.2 | 215 |
| gear Gear tier 5 | 24.5 | 19 |
| goal Find the Holders' Beacon drawings | 25.2 | 40 |
| tier Refining | 25.4 | 13 |
| tier Packaging | 25.7 | 14 |
| tier Advanced Materials | 25.8 | 9 |
| tier Holder Tech | 26.1 | 19 |
| tier Fusion Drive | 26.4 | 13 |
| tier Composite Arms | 27.1 | 45 |
| gear Gear tier 6 | 27.2 | 3 |
| tier Late Hulls | 28.4 | 75 |
| phase Footing | 30.0 | 92 |
| phase Lattice Mast | 31.4 | 88 |
| phase Core | 34.0 | 154 |
| phase Ignition | 35.6 | 94 |
| goal Light the Holders' Beacon | 35.7 | 0 |

| World | Hours |
|---|---:|
| outhold | 16.9 |
| cinder | 3.6 |
| rime | 4.9 |
| verdance | 3.6 |
| shard_belt | 6.7 |

**Headlines:** breathable air at 9.1 h; the Beacon lit at 35.7 h (the ending); a Living World at 14.2 h.
Of the 35.7 h, 15.9 h are the assumed world budgets and about 19.8 h the measured economy, of which
0.3 h is meals and fuel kept up along the way. Outhold's share is 16.9 h, past the 15 h target.

## What it said against the target (A2, before the v11 rounds)

The target is Valheim's 80–120 hours for a first run and roughly 15 hours a world. The model puts a run at
about 25 hours, and a world at 4–8 (Outhold 7.9, Cinder 3.7, Rime 4.8, Verdance 3.6, the Belt 5.3), most of
each world's share being the assumed scouting and vault budget rather than anything the economy asks for.

- **The economy is thin, not mistuned.** Once the factory runs, every milestone tier takes 5–70 minutes
  and every gear tier under 15. Raising counts across the board would only stretch the same few steps; the
  hours have to come from content: the plan's item, recipe and machine gap (about 45 items, 27 recipes,
  4 machines), deeper part chains for tiers 7–8 and the Beacon, and reasons to stay on each world.
- **Terraforming ran ahead of the ladder.** Before the retune the air was breathable at 5.8 h, before the
  first trip, and a Living World came at 12.3 h, before cargo flew. Fixed (below): the air now comes after
  the first trip and cargo, at 11.8 h. Blue Sky and Grass still arrive a few goals early (1.0 h and 4.8 h).
- **Machines can arrive after their stage has passed.** The fusion heater (opened at Grass, needs Cinder's
  uranium and a tier-3 drill) is built at 12.5 h, after Breathable Air; the fish farm and animal feeder
  after a Living World. The tier-3 park (biodome, heater 3, vent 3) climbs from the air to a Living World in
  about 4 h, as `test_life_stages` intends, so the later life machines add little. Not retuned: it hangs
  on when the player fetches uranium, which is order, not a table number.
- **The Beacon was minutes, not hours.** Before the retune its phases took 6, 6, 23 and 46 minutes against
  its own comment ("an hour or two" each). Fixed (below) to 25, 23, 46 and 46.
- **Hand-mining iridium** is the Core's and Ignition's bottleneck (no miner reaches tier-4 deposits). Fine
  as a reason to fly the Belt, but the ship drill would be the better tool; the model doesn't use it.

## Retuned

| Table | Value | Old | New |
|---|---|---|---|
| `Terraform.MACHINES` | heater heat | 0.6 | 0.2 |
| | vent pressure | 0.9 | 0.3 |
| | algae generator oxygen, biomass | 0.8, 0.2 | 0.27, 0.07 |
| | vegetube biomass, oxygen | 1.5, 0.4 | 0.5, 0.13 |
| | tree spreader biomass, oxygen | 5.0, 3.0 | 1.7, 1.0 |
| | heater Mk II heat | 6.0 | 2.0 |
| | vent Mk II pressure | 8.0 | 2.7 |
| | fusion heater heat, pressure | 45.0, 10.0 | 15.0, 3.3 |
| `Beacon.PHASES` | Footing | steel 300, frame 80, titanium alloy 40 | 1200, 320, 160 |
| | Lattice Mast | titanium alloy 160, rod 400, motor 40, glass 120 | 640, 1600, 160, 480 |
| | Core | supercomputer 30, heat sink 120, computer 60, iridium ingot 40 | 60, 240, 120, 80 |

Every machine before the air went to a third, so their ratios (each tier ten times the last) stay; the
tier-3 machines after the air are untouched. `tests/test_terraform.gd`'s two-heaters number moved with it.
Ignition was already 46 minutes and is unchanged. Milestone tiers, gear, recipes and node yields were not
retuned: the model shows them short, but they are short because there are few of them, not because a
number is off.

## v11 pacing round (2026-12-01)

What moved Outhold from 9.8 h to 16.9 h (the run from 27.4 h to 35.7 h):

- **The model asks what the game asks.** Farming and cooking, gear upgrades, fuel rods and the ship drill
  are in (above). Together they are small (meals and fuel 0.3 h, upgrades a few minutes a tier): the farm
  makes crops cheap.
- **Order.** Gear tier 3 now follows Rime (its drill needs Rime's aluminium); the farm follows the first
  ship.
- **Machines in time for their stage.** The fusion heater opens at Trees, not Grass, and burns hydrogen
  cells, not fission rods (`{hydrogen_cell 4, steel 12, copper ingot 6, circuit 6}`, all Outhold's), so it
  stands at 7.8 h, before the air (it was 12.5 h, after). The heater and vent Mk III take aluminium ingots
  (Rime) instead of titanium (Verdance, tier-3 drill); the insect hive lichen and glass instead of biofibre
  and resin; the fish farm lichen instead of biofibre; nutrient gel lichen instead of biofibre: the life
  machines no longer wait on Verdance, which comes after the life stages. They now stand within about two
  hours of opening (were up to four), the last (the animal feeder) at 14.0 h, before a Living World (14.2 h): a Living World now asks
  28M TI (was 20M), so the last life machine has a stage to bring, and the tier-3 park still climbs from
  the air within `test_life_stages`' band.
- **The late game asks more.** Milestone tiers 7 to 13 cost 1.8 times what they did (12 and 13 a further
  1.3), Beacon phases 3 times (relic parts, holder cores, quantum chips, plasma lenses, exotic matter and
  antimatter cells unchanged): the phases now take 92, 88, 155 and 91 minutes, the "hour or two" their
  comment asks.

## Against the arc bot (v14 P2, 2026-12-09)

The arc bot (`checks/arc.gd`, v14 P1) plays crash to ending through the game's own actions, fast-forwarding
the game clock (`Main.pass_time`, sleeping nights) and handed what it would otherwise mine (its ledger). Its
game clock at each terraforming goal measures the planet's side of the run, the machines' waiting, against
the model's:

| Goal | Model (h) | Bot (h) | Bot's machines |
|---|---:|---:|---|
| Reach Blue Sky | 1.1 | 0.75 | 7, two nights |
| Grow grass | 4.9 | 5.4 | 93, 13 more nights |
| Make the air breathable | 9.1 | 10.8 | 221, 16 more nights |

They agree within a fifth, though they get there differently: the bot builds only the first four machines
(heater, vent, algae generator, vegetube, two of each a night), the model a few of every tier as they open.
No stage takes no time or forever, so no number was changed. The Beacon's phases (the model's 30.0 to 35.6 h)
match what the bot was handed for them: 3,600 steel, 960 frames, 1,440 glass, 480 motors, 360 computers and
the rest of `Beacon.PHASES`. The arc check now holds the two together: a terraforming goal met further than
`Arc.PACE_FACTOR` (3) from the model's hour fails it, so a later change to the machines or the stages that
moves one and not the other shows in verify.
