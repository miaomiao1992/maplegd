#!/bin/bash
# Runs the GUT suite headless. Usage:
#   test/run_tests.sh                         # everything
#   test/run_tests.sh -gdir=res://test/unit -ginclude_subdirs   # one folder
#   test/run_tests.sh -gselect=test_packets   # scripts whose name has this
# GODOT overrides the executable, LOG keeps the full output in that file,
# TIMEOUT (seconds, default 900) caps the run.
#
# DEBUG=1 adds -d (GDScript warnings in the log). Under -d any script error
# stops at the debug> prompt, which ignores piped commands and re-breaks on
# end of input, so the run would never end: after MAX_BREAKS breaks it is
# stopped and reported as broken. Without -d, GUT itself fails the test that
# raised the error and the run goes on.
#
# Exit codes: 0 green, 1 failing tests, 3 stuck in the debugger (-d),
# 4 a script didn't load or nothing ran, 124 timed out; any other code is
# Godot's own exit (a crash, e.g. on quit), which fails the run too.
# The engine: $GODOT, else a "godot" on PATH, else the Windows build the project is developed against.
DEFAULT_GODOT="$APPDATA/Godot/app_userdata/Godots/versions/Godot_v4_8-beta2_win64_exe/Godot_v4.8-beta2_win64_console.exe"
GODOT="${GODOT:-$(command -v godot 2> /dev/null || echo "$DEFAULT_GODOT")}"
if ! command -v "$GODOT" > /dev/null 2>&1 && [ ! -x "$GODOT" ]; then
	echo "Godot not found at $GODOT. Set GODOT to your Godot 4.8-beta2 console executable." >&2
	exit 2
fi
MAX_BREAKS="${MAX_BREAKS:-300}"
cd "$(dirname "$0")/.." || exit 2
LOG="${LOG:-$(mktemp)}"
: > "$LOG"
DEBUG_FLAG=""
[ "${DEBUG:-0}" = 1 ] && DEBUG_FLAG="-d"
timeout "${TIMEOUT:-900}" "$GODOT" --headless $DEBUG_FLAG --path . \
	-s res://addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json -gexit "$@" \
	< /dev/null > "$LOG" 2>&1 &
# This run's own timeout process: stopping it stops its Godot.
runner=$!
status=""
while kill -0 "$runner" 2> /dev/null; do
	if [ "$(grep -c "Debugger Break" "$LOG")" -gt "$MAX_BREAKS" ]; then
		kill "$runner" 2> /dev/null
		status=3
		break
	fi
	sleep 1
done
wait "$runner" 2> /dev/null
status="${status:-$?}"
clean() { sed -e 's/\x1b\[[0-9;]*m//g' "$LOG"; }
if [ "$status" = 3 ]; then
	echo "BROKEN: Godot kept breaking into the debugger. First breaks:"
	clean | grep "Debugger Break" | awk '!seen[$0]++' | head -5
fi
# GUT's run summary: every failing or pending test with its reason, and the
# totals.
clean | sed -n '/= Run Summary/,$p' | grep -v "^\s*$"
# GUT only warns when a test script doesn't parse (it skips it) and exits 0
# when nothing ran, so those fail the run here.
problems="$(clean | grep -E "Parse Error|does not extend GutTest|\[GUT ERROR\]" | awk '!seen[$0]++')"
if [ -n "$problems" ]; then
	echo "FAILED: scripts didn't load or GUT reported an error:"
	echo "$problems"
	[ "$status" = 0 ] && status=4
elif ! clean | grep -q "= Run Summary"; then
	echo "FAILED: GUT printed no run summary."
	[ "$status" = 0 ] && status=4
fi
# Any other code is Godot's own: e.g. a crash on quit after a green summary
# (0afc493 fixed one that exited 139).
case "$status" in
	0 | 1 | 3 | 4 | 124) ;;
	*) echo "FAILED: Godot exited with $status (a crash?), whatever the summary says." ;;
esac
echo "exit $status (full log: $LOG)"
exit "$status"
