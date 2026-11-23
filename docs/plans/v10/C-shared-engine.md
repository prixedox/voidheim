# v10 C: Move onto the shared engine

Part of the [v10 roadmap](../2026-11-23-v10-roadmap.md).

**Why:** Outhold keeps its own copies of input binding, the sound list, quality settings and parts of the
camera. Engine 076e84e (with 0ac26fb on top) can now take a game's own lists, so these copies can go.
Fewer copies means fixes made for Come Up reach Outhold too.

**Rules:** never edit `godot/addons/engine`; anything missing goes to the engine session as a request. One
move per commit, with the full sweep passing after each (tests, all checks, `tools/check_coop.sh`).

## C0. Pull the engine

```
git stash push -m "pilot_anim task-19 clips (unused)" tools/blender/pilot_anim.py
git subtree pull --prefix=godot/addons/engine ../engine addon --squash -m "Pull engine: ..."
git stash pop
cd godot && godot --headless --import && godot --headless --script res://tests/run.gd
```

Then the full sweep. Nothing in Outhold uses the new parts yet, so it must pass unchanged. If it doesn't,
report the break to the engine session before going on.

## C1. Input: `InputBindings.register`

**Now:** 22 actions written by hand in `godot/project.godot` `[input]`, plus `tools/gamepad.gd` for the pad.

**Steps:**
1. Read `addons/engine/core/input_bindings.gd` (`register(actions)`, `key()`, `mouse()`).
2. Write the action table once in a new `game/controls.gd` (keys, mouse buttons, pad buttons) and call
   `InputBindings.register` from it at start.
3. Remove the `[input]` section from `project.godot` once the table covers every action.
4. Check: a new `checks/controls.gd` asserts every action the game reads (`grep is_action` over `game/`)
   exists in `InputMap` with at least one key and one pad event.
5. Rebinding in the settings panel only if the engine offers it; otherwise note it, don't build it here.

## C2. Sound: `SoundBank.register` and footing

**Now:** `game/audio.gd` plays sounds made by `VoidSynth` (`sim/synth.gd`) through Outhold's own players
and pools. Footsteps are one sound for all ground.

**Steps:**
1. Register each `VoidSynth.NAMES` sound with `SoundBank.register(name, make, variants, loop)`, `make` being
   a callable that returns `VoidSynth`'s stream.
2. Switch one-shots to `Sfx.at(name, pos, db)`. Keep Outhold's breath and storm loop logic
   (`loop_now`, `loop_rate`) if `Sfx` has no rate control; ask the engine session if needed.
3. **Footing:** `Sfx.setup(footing_at)` with a callable that says what's under a point: `dirt` on bare
   ground, `snow` on frost or snow, `rock` on landmarks and boulders, `metal` on floors, decks and ships,
   `water` when wading. Then `Sfx.footstep(pos, db)` on each stride.
4. Keep `Audio.heard` (play counts) working: the sound checks rely on it. Either keep a thin wrapper that
   counts, or move the counting to the engine if it offers it.
5. Check: `checks/sounds.gd` still hears everything; a new check walks from dirt onto a floor and hears
   the metal step.

## C3. Graphics quality

**Now:** `sim/quality.gd` (`Quality.ORDER = low, medium, high`), the settings panel stores it, and the
effects (volumetric fog in `game/sky.gd`, shadows and others) read it in several places.

**Steps:**
1. Read `GraphicsQuality.level(q)` to see what each engine level sets (resolution scale, shadows, fog, AA).
2. Map Outhold's three levels to `Settings.Quality`. Apply with
   `GraphicsQuality.apply(q, viewport, environment, sun)` when the world loads and when settings change.
3. Keep Outhold-only switches (volumetric fog on High only, dust ribbons, landmark draw distance) on the
   same level value, in one place.
4. Remove `sim/quality.gd` once nothing reads it.
5. Old settings files with `quality = "medium"` must still load: map the string.
6. Measure frame time on each level (F1) before and after; it must not get worse.

## C4. Camera: lock-on and chase

**Now:** Outhold's camera (`game/player/player.gd`) takes `FollowCamera`'s numbers but is its own node,
because it also locks on (task 6) and follows ships.

**Steps:**
1. Replace the player's camera node with the engine's `FollowCamera`: `follow(player)`, and
   `set_profile(height, arm)` for the suited pilot.
2. Lock-on: `FollowCamera.lock_on(creature)`, `release_lock()`, `is_locked()`. Keep Outhold's choice of
   target (nearest the aim within 18 m) and its let-go rules; only the camera move moves.
3. Ships and rover: `chase(vehicle, height, arm)` when boarding, `stop_chase()` when leaving.
4. Camera shake and FOV with speed already come from `FollowCamera`'s numbers; remove the copies.
5. Checks that must still pass: `camera`, `lockon`, `ship`, `rover`, `docking`, `parking`.

**Risk:** the biggest of the moves. Do it last and alone.

## C5. Textures: `TexCache.register`

**Now:** only two places generate textures (`game/tracks.gd` boot and tyre prints, `game/ui/world_map.gd`).

**Recommendation:** register the boot and tyre prints with `TexCache` (two small textures), leave the world
map alone (it is a per-world image, not a cached kind). Small win; do it only alongside another move.

## C6. Optional: finger bones (0ac26fb)

1. Add six bones to the pilot in Blender (`pilot_engine.py`): `L/R_Fingers`, `L/R_FingerTips`, `L/R_Thumb`,
   parented to the hands as the engine expects (read the engine's bone list).
2. Re-weight the glove fingers to them.
3. Re-export `art/pilot_body.glb`; `has_fingers()` turns true; `set_grip` closes the hands round the drill.
4. Check: `checks/pilot_body.gd` asserts `has_fingers()` and that the finger bones rotate when gripping.
5. Capture: a close-up of the hand on the drill.

## Done when

`project.godot` has no `[input]` section, `sim/quality.gd` is gone, footsteps change by surface, the
camera is the engine's, the sweep passes, and the "Shared engine" notes in the plan and in memory list
what was adopted.
