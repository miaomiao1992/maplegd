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
GODOT="${GODOT:-$APPDATA/Godot/app_userdata/Godots/versions/Godot_v4_8-beta1_win64_exe/Godot_v4.8-beta1_win64_console.exe}"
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
echo "exit $status (full log: $LOG)"
exit "$status"
