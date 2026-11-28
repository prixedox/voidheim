# Old saves

Each save here was written by the game's own `SaveData` at an earlier release, so today's game can be
tested against the real format of its time (`tests/test_save_compat.gd`).

| File | Made at | Holds |
|---|---|---|
| `8.1.0.save` | `v8-p9` (c8ee3b8, 8.1.0, before v9) | `fed`, crawler specimens (trophies) in the pack, a dropped pack and a chest, a beaten queen |
| `9-mid.save` | `0794b2e` (v9 task 22) | the same in that version's format, with `meals` in place of `fed` |

To make one: `git worktree add --detach <dir> <commit>`, copy a script into `<dir>/godot` that fills a
`SaveData` and writes `to_json()` (it should first check that `SaveData.parse` takes its own output), run
`godot --headless --import` and then `godot --headless --script res://<script>.gd -- <out>`, and remove the
worktree. Every later change to the save format adds a migration and a save made just before it.
