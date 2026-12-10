#!/usr/bin/env bash
# Verifies Outhold headless: import, unit tests, every play-check, then co-op. Exits 0 only if all pass.
#   tools/verify.sh              everything
#   tools/verify.sh tests        import and unit tests only (about a minute)
#   tools/verify.sh checks [n…]  import and play-checks (all, or the named ones)
#   tools/verify.sh coop         import and the two-instance co-op check
# JOBS sets how many checks run at once (default: a third of the cores, at least 2). Logs go to
# $VERIFY_LOGS (default /tmp/outhold-verify-<pid>); a failure prints its log's last lines.
# Run it from a worktree of the commit you mean to verify, not a tree you are still editing.
set -u
cd "$(dirname "$0")/.."
mode=${1:-all}
[ $# -gt 0 ] && shift
logs=${VERIFY_LOGS:-/tmp/outhold-verify-$$}
mkdir -p "$logs"
jobs=${JOBS:-$(( $(nproc) / 3 > 2 ? $(nproc) / 3 : 2 ))}
failed=0

# A new class_name resolves only after an import.
if ! timeout 900 godot --headless --import > "$logs/import.log" 2>&1; then
	tail -20 "$logs/import.log"
	echo "verify: import failed ($logs/import.log)" >&2
	exit 1
fi

run_tests() {
	# v14 C2: a compile error in the run fails it too, though its tests may still pass on a later load.
	if timeout 900 godot --headless --script res://tests/run.gd > "$logs/tests.log" 2>&1 && ! grep -q "Compile Error" "$logs/tests.log"; then
		echo "tests: $(tail -1 "$logs/tests.log")"
	else
		grep -m3 -A1 "Compile Error" "$logs/tests.log"
		grep -A3 '^FAIL' "$logs/tests.log" | head -40
		echo "tests: FAILED, $(tail -1 "$logs/tests.log") ($logs/tests.log)"
		failed=1
	fi
}

run_checks() {
	local names=("$@")
	if [ ${#names[@]} -eq 0 ]; then
		names=($(ls checks/*.gd | xargs -n1 basename | sed 's/\.gd$//' | grep -v '^net_'))
	fi
	rm -f "$logs/checks.txt" "$logs/times.txt"
	printf '%s\n' "${names[@]}" | xargs -P "$jobs" -I{} sh -c \
		'extra=""; t=300; [ "{}" = arc ] && extra="--save-file=user://arc-verify.save" && t=600; s=$(date +%s); timeout $t godot --headless --path . -- --check={} $extra > "$1/{}.log" 2>&1; c=$?; echo "$(( $(date +%s) - s )) {}" >> "$1/times.txt"; echo "$c {}" >> "$1/checks.txt"' _ "$logs"
	# v14 N5: a check the engine crashed under it (132, abort 134, segfault 139: a rare engine crash on a thread
	# no script runs, seen in full runs and never alone) runs once more on its own. It counts as passed
	# if it passes then, and is named here with the crash's log kept beside it.
	local crashed
	crashed=$(grep -E '^(132|134|139) ' "$logs/checks.txt" | cut -d' ' -f2)
	for n in $crashed; do
		mv "$logs/$n.log" "$logs/$n.crash.log"
		local extra="" t=300
		[ "$n" = arc ] && extra="--save-file=user://arc-verify.save" && t=600
		timeout $t godot --headless --path . -- --check=$n $extra > "$logs/$n.log" 2>&1
		local code=$?
		sed -i "s/^[0-9]* $n\$/$code $n/" "$logs/checks.txt"
		echo "crashed: $n ($(grep -m1 -E 'handle_crash|Aborted|signal' "$logs/$n.crash.log" || echo 'no message'); $logs/$n.crash.log), $([ $code -eq 0 ] && echo 'passed' || echo 'failed') on its own"
	done
	local bad
	bad=$(grep -v '^0 ' "$logs/checks.txt" | cut -d' ' -f2)
	for n in $bad; do
		echo "== $n"
		grep -E '^check|SCRIPT ERROR' "$logs/$n.log" | head -5
	done
	echo "checks: $(( $(wc -l < "$logs/checks.txt") - $(echo -n "$bad" | grep -c .) )) of $(wc -l < "$logs/checks.txt") passed"
	[ -z "$bad" ] || failed=1
}

run_coop() {
	if timeout 300 tools/check_coop.sh > "$logs/coop.log" 2>&1; then
		echo "coop: passed"
	else
		cat "$logs/coop.log"
		echo "coop: FAILED"
		failed=1
	fi
}

case $mode in
	tests) run_tests ;;
	checks) run_checks "$@" ;;
	coop) run_coop ;;
	all) run_tests; run_checks; run_coop ;;
	*) echo "verify: unknown mode $mode (all, tests, checks, coop)" >&2; exit 2 ;;
esac
echo "logs: $logs"
exit $failed
