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
- **Left out**: deaths, detours, building a home for its own sake, farming and cooking, gear upgrades, fuel
  burned over time, ships beyond the first. The model is a floor on the economy, not a forecast.

## The report (after the retune)

Times are hours into the run when the step is met; work is the minutes the step itself took.

| Step | Met at (h) | Work (min) |
|---|---:|---:|
| goal Mine stone and iron ore | 0.0 | 1 |
| goal Set down a fabricator | 0.0 | 1 |
| goal Smelt an iron ingot | 0.1 | 3 |
| goal Build an oxygen generator in a room | 0.3 | 15 |
| gear Gear tier 1 | 0.4 | 4 |
| build Heater | 0.6 | 14 |
| goal Start warming the moon | 0.6 | 14 |
| stage Thin Haze | 0.7 | 40 |
| goal Reach Blue Sky | 1.0 | 0 |
| stage Blue Sky | 1.0 | 18 |
| goal Automate: miner, belt and smelter | 1.4 | 47 |
| build Pressure Vent | 1.5 | 8 |
| build Algae Generator | 1.6 | 6 |
| goal Power the factory | 1.7 | 1 |
| stage Ice Thaw | 1.7 | 43 |
| tier Logistics | 1.8 | 7 |
| tier Assembly | 1.9 | 8 |
| stage First Rain | 2.4 | 40 |
| goal Defeat a guardian | 2.6 | 45 |
| gear Gear tier 2 | 2.7 | 1 |
| build Heater Mk II | 2.9 | 15 |
| tier Throughput | 3.0 | 5 |
| goal Build a ship that flies | 3.1 | 7 |
| stage Lakes | 3.2 | 50 |
| goal Fly to another world | 3.3 | 10 |
| build Pressure Vent Mk II | 3.6 | 16 |
| stage Moss | 3.8 | 38 |
| stage Grass | 4.8 | 60 |
| goal Grow grass | 4.8 | 0 |
| world Cinder | 7.1 | 215 |
| stage Trees | 7.2 | 140 |
| build Vegetube | 7.2 | 2 |
| world Rime | 10.8 | 215 |
| build Tree Spreader | 10.8 | 4 |
| tier Shipping | 11.1 | 16 |
| goal Send cargo by rocket | 11.2 | 8 |
| gear Gear tier 3 | 11.4 | 8 |
| goal Make the air breathable | 11.8 | 0 |
| stage Breathable Air | 11.8 | 280 |
| build Fusion Heater | 12.5 | 67 |
| tier Heavy Industry | 13.6 | 68 |
| build Biodome | 13.7 | 5 |
| tier Deep Mining | 14.0 | 20 |
| stage Flowers | 14.1 | 138 |
| build Heater Mk III | 14.2 | 7 |
| build Vent Mk III | 14.3 | 7 |
| build Insect Hive | 14.3 | 3 |
| stage Insects | 14.5 | 24 |
| stage Fish | 14.9 | 24 |
| stage Animals | 15.4 | 30 |
| stage Living World | 15.9 | 30 |
| world Verdance | 17.9 | 215 |
| build Fish Farm | 18.0 | 4 |
| build Animal Feeder | 18.1 | 6 |
| gear Gear tier 4 | 18.1 | 1 |
| world Shard Belt | 21.7 | 215 |
| gear Gear tier 5 | 21.9 | 14 |
| goal Find the Holders' Beacon drawings | 22.6 | 40 |
| tier Refining | 22.8 | 11 |
| tier Packaging | 22.9 | 11 |
| phase Footing | 23.4 | 25 |
| phase Lattice Mast | 23.7 | 23 |
| phase Core | 24.5 | 46 |
| phase Ignition | 25.3 | 46 |
| goal Light the Holders' Beacon | 25.3 | 0 |

| World | Hours |
|---|---:|
| outhold | 7.9 |
| cinder | 3.7 |
| rime | 4.8 |
| verdance | 3.6 |
| shard_belt | 5.3 |

**Headlines:** breathable air at 11.8 h; the Beacon lit at 25.3 h (the ending); a Living World at 15.9 h.
Of the 25.3 h, 15.9 h are the assumed world budgets and about 9.4 h are the measured economy.

## What it says against the target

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
