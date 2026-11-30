---
name: next-task
description: Do the next open task of the current Outhold plan end to end (build, check, verify, commit, Progress line). Use for "continue", "next task", or with /loop to work through the plan.
---

1. Read the plan named in `CLAUDE.md` (its **Order** and **Progress** sections) and pick the first task in
   the order with no Progress line. If every task is done, say so and stop (end a /loop).
2. Read only the code the task touches; use the `locator` agent to find it rather than reading
   `godot/game/main.gd` whole.
3. Build it to the task rules in `CLAUDE.md`: sim and unit test, play-check that fails with the feature off,
   captures looked at for anything visible.
4. Run `/verify`. Fix until it passes.
5. Append the Progress line in the plan's style (what was built, the names of what holds it, the check
   and test, "Changed from the plan" and "Not done" where true), then commit by path in one command:
   `git add -- <paths> && git commit -m "feat: …, v11 <id>"`.
6. One short status line to the user: the task, the commit, the verify result.
