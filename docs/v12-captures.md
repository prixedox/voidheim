# v12 captures review (2026-12-01)

Taken one at a time on `v12-looks-review` (from `v11-big-game` 779cc0a), 1280x720, llvmpipe, default
`--capture-wait` (180 frames). A wait of 60 frames is too short: the follow camera hasn't pulled back from
the pilot's head yet and the shot shows the inside of the body (that, not a bug, was the "blocked view"
first seen in `creatures` and `dusk`).

Fix made: Cinder's fog 0.0042 to 0.0024 and sky haze 0.9 to 0.6, Rime's fog 0.0028 to 0.0018
(`game/sky.gd` WORLD_AIR, 656c204). `go_cinder` and `go_rime` were not re-taken after it; `ashfall`,
`snow` and `cryo_plant` were.

| Shot | Looks right? | Fixed | Still looks off |
|---|---|---|---|
| go_cinder | partly | fog thinned (not re-taken) | orange haze washed out everything past ~15 m; no lava cracks visible by day |
| go_rime | partly | fog thinned (not re-taken) | heavy grey haze; ice spikes read as brown cones |
| arrived | yes | | |
| dusk | yes | | the pilot and pod at dusk; fine |
| base | yes | | |
| base_night | yes | | |
| crafting | yes | | gear row truncates "Han..." in the pack column |
| map | yes | | labels overlap in the cluster round the start ("Holder vault", "Signal beacon", "Cave mouth") |
| creatures | yes | | teal/green triangle on the ground at the world origin (see below) |
| boss | no | | the boss bar and "Rift Queen rises!" show, but the camera faces a pod-like wreck; the boss is not in frame |
| boss_slam | no | | same as boss: no boss and no telegraph ring in frame |
| action | yes | | sparks read well; origin triangle under the feet |
| liftoff | partly | | no thruster flames visible on the lifting ship (throttle-scaled flames may be ~0 in a held frame) |
| landing | partly | | shows only the pilot by the pod, no ship landing; origin triangle |
| cockpit | partly | | cabin reads, but the floor is a glaring flat orange (lights or paint too bright) |
| ship_detail | yes | | nav lights, gear and cabin read |
| factory | yes | | lamps, cables and belts all show; fission steam/flue positions look plausible |
| build_rise | yes | | wall rising with cyan band |
| airlock_open | partly | | the door shows shut, not open |
| storm | yes | | sand sheets and haze read |
| ashfall (cinder) | yes | | strong lava cracks and glow, very saturated red; close to too much bloom |
| snow (rime) | partly | | taken at night: almost all dark blue, snow flakes only |
| puddles | partly | | wet patches show, no rain rings visible |
| meteors (belt) | yes | | drifting debris and streaks read well |
| props (outhold) | partly | | few props near the start (kept clear); origin triangle alone in view |
| journal | yes | | |
| journal_beasts | yes | | turntable crawler reads |
| tutorial | partly | | the E badge floats over the fabricator, but the bottom-right card is not visible |
| gesture_build | yes | | arm reaches out |
| gesture_weld | yes | | both hands at chest |
| gesture_pickup | yes | | stoop reads |
| eat | no | | pilot just holds the drill; no eating pose |
| floating | partly | | float pose reads; a dark round blob sits by the pack next to the flame |
| cave_b | partly | | a flat orange disc floats in mid-air in the chamber |
| cave_c | yes | | |
| cryo_plant (rime) | yes | | |
| furniture | yes | | all six pieces in a row |
| title | yes | | live backdrop, version corner |
| settings | yes | | BACK sits tight above the key hint row |
| credits, pause, opening, beacon_ending | not reviewed | | the batch was still running at wrap-up |

## The origin triangle

A flat teal-and-green triangle (about 1.5 m) lies on the ground at the world origin, the start spot every
pose without its own position uses. It shows with the pilot hidden (`props`), so it isn't the rig. It is not
a MeshInstance3D within reach of the camera; not found yet. Likely a v12 node added at the origin
(a marker, ghost or decal left at Vector3.ZERO).
