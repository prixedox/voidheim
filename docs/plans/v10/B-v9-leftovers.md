# v10 B: Finish the v9 leftovers

Part of the [v10 roadmap](../2026-11-23-v10-roadmap.md).

**Why:** the v9 progress notes list small things left out. Each one is a gap a player will notice. They are
independent; do them in any order. Each ends with a test or check that fails with the feature switched
off, like the v9 tasks.

(Dropped from the first draft: "relays draw power". Task 26 already did it: `LifeSupport.POWER` has
`o2_relay: 3.0`.)

## B1. Flinches come from where the blow came from

**Now:** `PilotRig.flinch()` (`game/player/pilot_rig.gd:60`) always passes a point in front of the pilot to
`BodyMesh.flinch(from)`. The player's damage functions take no direction: `receive_hit(raw)`,
`take_impact(raw)`, `take_shock(raw)` in `game/player/player.gd`, plus the landing flinch.

**Steps:**
1. Give `PilotRig.flinch` a world-space `from: Vector3` parameter and pass it to `_body.flinch(from)`.
2. Give `receive_hit`, `take_impact` and `take_shock` a `from: Vector3` parameter.
3. Callers in `game/main.gd`:
   - `_take_blow` (about line 3030): the creature's position (it already works out `to` for `hud.hit_from`).
   - Lightning (about line 1082): the bolt's ground point.
   - Meteors (about line 1095): the impact point.
   - Fall landing (`_land`): from below, `global_position + Vector3.DOWN`.
   - Breach (`_crack`) has no source: keep the front.
4. `checks/pilot_body.gd`: hit the pilot from behind and check the flinch leans the body forward (the
   chest bone moves away from the source), and from the front leans it back.

## B2. Co-op copies show what the player does

**Now:** `_update_net` in `game/main.gd` (about line 1806) sends `pos, yaw, loop, air, body`. Puppets are
plain `PilotRig`s driven from that. They don't show swings, dodges, the patch, footprints or rover tracks.

**Steps:**
1. Add a `move` field to the state: a short event name plus a counter, e.g. `{"move": "dodge", "n": 17}`,
   set when the local player dodges, patches, swings or lands a heavy swing. A counter instead of a flag,
   so a lost packet doesn't replay or drop the move.
2. In `_update_net`, when a puppet's `n` changes, call the matching `PilotRig` method: `dash(dir, s)`,
   `patch(s)`, `swing()`. The dodge needs a direction: send it in the state as `dir`.
3. Footprints: every puppet presses boot prints the same way as the player (every 0.75 m walked on bare
   ground or snow). Move the stride counter out of the player into a small helper both use, then call
   `tracks.boot` for puppets too.
4. Rover tracks for a guest's rover: the host already draws ships; lay tyre tracks for any rover with its
   wheels on the ground, not only the local one.
5. Extend `checks/net_host.gd` / `net_guest.gd`: the guest dodges, and the host's puppet of the guest
   reports `is_dodging()`; the host walks, and the guest sees prints.

**Risk:** state size. Keep events as short strings; the state already goes out at a fixed rate.

## B3. The rover carries an air tank

**Now:** `Expedition.spare` counts air to the nearest refill (pod, base generator, relay) and the
canisters you carry. The rover has nothing.

**Steps:**
1. A rover (a ship with wheels and no thrusters, as `ship_body.gd` already tells apart) holds a tank of
   N seconds of air, refilled when parked within a relay's reach or by the pod.
2. Sitting in the rover refills the suit from the tank; the tank empties as it does.
3. `Expedition.spare` counts a parked rover within reach as a refill point while its tank has air.
4. HUD: show the tank in the rover's panel.
5. Save the tank in the ship's save entry; old saves load with a full tank.
6. Test: `tests/test_expedition.gd` covers the tank emptying, refilling and counting as a refill point.
   Check: `checks/expedition.gd` drives out, sits in the rover, and the suit's air rises.

## B4. Rime's darkness

**Now:** `Cold.BODY.rime` makes Rime cold by day and night. Task 27 left out "long darkness, so lights and
heaters decide where you can go". There is no suit lamp and no floodlight piece.

**Steps:**
1. Rime's nights get longer and darker: a per-body night share and night light level in `SolarSystem` /
   `SkyCycle` (check where day length lives first).
2. **Suit lamp:** a toggle (key L, new input action) for a spotlight on the pilot's chest. It costs a
   little power from the suit: a small extra air drain, so it is a choice.
3. **Floodlight:** a new build piece (`sim/build.gd`), powered, lighting a wide circle. Modelled in
   `tools/blender/base_pieces.py`.
4. Creatures on Rime keep less sight in the dark but more near lights, so lights are both safety and bait.
   Keep it simple: one sight multiplier by light level.
5. Test: the per-body night rule and the lamp's drain. Check: night on Rime, lamp on, light reaches 15 m;
   a floodlight lights the ground within its radius (sample the light energy at points).
6. Capture: Rime night with lamp and a floodlight.

**Risk:** frame time. Lights with shadows are costly on the UHD 620; floodlights cast shadows on High only.

## B5. Room air is saved

**Now:** `room_air` (`game/main.gd:99`) starts full on every load.

**Steps:**
1. Add `room_air` to `SaveData` (`sim/save_data.gd`), written and read like the other world numbers.
2. Saves without it load full (the default), so no version bump is needed; check how `from_dict` handles
   missing fields first.
3. Test: `tests/test_save*.gd` round-trips a half-empty `room_air`.

## B6. Boulder fields and cliff bands

**Now:** task 15 placed mesas, arches and spires (`tools/blender/landmarks.py`, `game/landmark_field.gd`).
Between them the ground is smooth.

**Steps:**
1. **Boulder fields:** clusters of 10–30 rocks from the existing `tools/blender/rocks.py` models, placed by
   the seed on a grid like `Points.of`, clear of the landing site, base area and points. Multimesh per
   cluster for frame time. Collision on the big ones only.
2. **Cliff bands:** where the terrain slope is steepest along a line (sample `terrain_gen.height`), lay a
   strip of rock-face meshes so steep ground reads as cliff instead of smooth green-grey.
3. Test: placement keeps clear and is seeded. Captures from the pod.
4. Measure frame time before and after (see F1).

## B7. Airlock door model

**Now:** the airlock's door panel is a flat slab. `base_pieces.py` already has `airlock_rim` and
`airlock_face`.

**Steps:** model a proper door in `base_pieces.py` (framed panel, window, warning stripes, handle) that
slides up when opened, re-export, and check the close-up capture.

## B8. Decide on `pilot_anim.py`

The uncommitted task 19 clips are unused since `BodyMesh` took over. Martin chooses: commit them as
reference, or drop them. Until then they stay stashed around every engine pull.

## B9. Stepping out of a wide rover breaks it

**Found during B3.** `VoidPlayer.leave_ship` puts the pilot two blocks along the ship's x axis. On a
rover five blocks wide, that spot is inside an outer wheel. The pilot's collision comes back inside the
wheel, shoves it off, and the rover splits.

**Steps:**
1. Step out beside the ship's real extent: one block beyond the widest block on the side, or the
   nearest open cell next to the cockpit.
2. Check: board a five-wide rover, step out, and the ship still holds all its blocks with the pilot
   standing clear. Then remove the same-frame move that works around this in `checks/expedition.gd`.
