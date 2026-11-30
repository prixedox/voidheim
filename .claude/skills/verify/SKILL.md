---
name: verify
description: Verify Outhold headless (import, unit tests, all play-checks, co-op) and report only what failed. Use before every commit, after a merge or an engine pull, or when asked to verify or run the sweep.
context: fork
---

Run `godot/tools/verify.sh $ARGUMENTS` from the repository root (no arguments: everything; `tests`,
`checks [name…]` or `coop` for one part). Give the Bash call a 600000 ms timeout.

Report back in a few lines: the pass counts per part, and for each failure its name, the first error line
and the log path the script printed. Do not try to fix anything.

If a check fails, rerun just that check once (`godot/tools/verify.sh checks <name>`): some checks are
sensitive to load. Report it as flaky if it passes alone, as failing if it fails again.
