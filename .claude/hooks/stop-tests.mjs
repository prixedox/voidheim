// Stop hook: when a turn ends with uncommitted GDScript changes under godot/, run the unit tests (about a
// minute) and send Claude back to work if they fail. Clean trees and turns that changed no .gd pass at once.
// Works from a worktree too: the tree is the hook input's cwd, not CLAUDE_PROJECT_DIR.
import { execFileSync, spawnSync } from "node:child_process";

let input = "";
for await (const chunk of process.stdin) input += chunk;
const { cwd } = JSON.parse(input || "{}");

let root;
try {
	root = execFileSync("git", ["rev-parse", "--show-toplevel"], { cwd, encoding: "utf8" }).trim();
} catch {
	process.exit(0);
}
const changed = execFileSync("git", ["status", "--porcelain", "--", "godot"], { cwd: root, encoding: "utf8" })
	.split("\n")
	.filter((l) => l.endsWith(".gd") && !l.includes("godot/addons/engine/"));
if (changed.length === 0) process.exit(0);

const run = spawnSync("godot/tools/verify.sh", ["tests"], { cwd: root, encoding: "utf8", timeout: 900_000 });
if (run.status === 0) process.exit(0);
const out = `${run.stdout ?? ""}${run.stderr ?? ""}`.split("\n").slice(-40).join("\n");
process.stderr.write(`Unit tests fail with the uncommitted changes; fix them before stopping:\n${out}\n`);
process.exit(2);
