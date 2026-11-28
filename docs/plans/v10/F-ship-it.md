# v10 F: Ship it

Part of the [v10 roadmap](../2026-11-23-v10-roadmap.md).

**Why:** the game has never been measured on the target laptop since the Godot move, has no export setup,
and its branch is 74 commits ahead of `master`.

## F1. Measure frame time on the UHD 620

**Now:** `docs/perf/6.x.json` hold runs from the old web version (fps, work ms, p95, draw calls, triangles
per scene and quality). Nothing has been measured in Godot.

**Steps:**
1. Add a `--bench=<scene>` mode next to `--capture` in `godot/tools/` that loads a fixed seed, puts the
   camera at a fixed spot, waits for streaming to settle, then records 20 s of frame times and writes the
   same JSON fields as before (fps, mean and p95 frame ms, draw calls, triangles from `Performance`).
2. Scenes: `pod` (landing site, looking at landmarks), `storm` (dust storm at its peak), `base` (a large
   saved base with factory running), `pack` (a fight with a pack and a burrower), `rime-night` (after B4).
3. Run each on low, medium and high on the UHD 620. Save as `docs/perf/10.1.json`.
4. Target: 60 fps on low, 30 fps on high, p95 under 33 ms on low. Whatever misses gets a fix: draw
   distance, multimesh, fewer shadowed lights, dust density by quality.
5. Re-run after B6 (boulders), C3 (quality) and every look change.

**Done when:** the JSON exists, and every scene meets the target or has a written reason and a fix task.

**Done 2026-11-23:** see `docs/perf/10.md`. Targets as met: Low 60 fps (51–71, the low ones within run
noise), Medium 30 (30–37); High has no UHD 620 target.

## F2. Export presets and builds

1. Install the Godot 4.7.2 export templates (check `~/.local/share/godot/export_templates`).
2. Add `godot/export_presets.cfg` with Linux x86_64 and Windows x86_64 presets. Exclude `tests/`, `checks/`,
   `captures/` and `tools/` from the pack (keep `tools/capture.gd` only if the game loads it at start;
   check first).
3. A `tools/export.sh` that runs `godot --headless --export-release` for both, into `build/` (git-ignored).
4. Smoke test: start the Linux build, start a new world, save, quit, load. Run the Windows build under Wine
   if available, or note it as not verified.
5. Size check: report the pack size; the generated audio and textures are made at start, so it should be
   small.

**Done 2026-11-28:** `godot/export_presets.cfg` (Linux and Windows x86_64, pack embedded, `checks/`,
`tests/` and `captures/` left out; `tools/` stays because its four scripts are autoloads, and `Net` is the
real co-op code) and `godot/tools/export.sh` into `build/` (git-ignored). Sizes: Linux 97.6 MB, Windows
133 MB, of which the game's pack is about 24 MB (the rest is the engine template). Smoke test, Linux
build, headless, `--host`, with Martin's save moved aside and put back byte for byte afterwards: a new
world autosaved at t=420 s, and a second start loaded it and saved again at 480 s, with no errors. The
Windows build starts under Wine (headless) and autosaves. Not checked: either build with a window and a
GPU, or the menu's own New/Load buttons by hand.

## F3. Save compatibility

**Now:** `SaveData.from_dict` migrates versions 1 and 2 to the current `VERSION` and refuses others.

**Steps:**
1. Keep a folder of old saves: `godot/tests/saves/` with one save from before v9 (with trophies, offerings
   and specimens in it) and one from mid-v9. Make them from old commits if none exist (`git worktree` at an
   old commit, play a check that saves).
2. `tests/test_save_compat.gd` loads each and asserts the world comes up: items present, no error.
3. Every later save format change adds a migration and a saved example.

**Done 2026-11-28:** `godot/tests/saves/` holds `8.1.0.save` (from `v8-p9`, before v9: `fed`, crawler
specimens in the pack, a dropped pack, a chest, a beaten queen) and `9-mid.save` (from `0794b2e`), each
written by that commit's own `SaveData` in a temporary worktree (the README says how).
`tests/test_save_compat.gd` loads both and checks the pack, base, chest, dropped pack, bosses and
stations, then saves and loads again. Both already loaded; no migration was needed (the specimen items
are still defined, and the old `fed` key is ignored).

## F4. Merge into `master`

1. Once A has had at least one session and F1 is measured, merge `v9-frontier` into `master` (no
   fast-forward, so the v9 work stays one visible branch).
2. Run the full sweep on `master` after the merge.
3. New work starts on a `v10-*` branch.

## F5. Housekeeping (Martin's calls)

- `art_refs/raw/`: untracked. Commit, add to `.gitignore`, or delete.
- Stash `come-up-engine-merge-wip`: old, from before the engine subtree. Only Martin can drop a stash.
- `tools/blender/pilot_anim.py` uncommitted clips: see B8.
