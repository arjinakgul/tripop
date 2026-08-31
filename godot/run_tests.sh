#!/usr/bin/env bash
# Headless test run. Usage: GODOT=/path/to/godot ./run_tests.sh
#
# GDScript runtime errors cannot be caught from inside the language, and they do
# not fail the process on their own — so a test can die half-way through and
# still look green. This wrapper treats any SCRIPT ERROR on the console as a
# failure, which is how the soak test's crash was caught.
set -uo pipefail

GODOT="${GODOT:-godot}"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

"$GODOT" --headless --path "$PROJECT_DIR" res://tests/tests.tscn >"$LOG" 2>&1
status=$?

cat "$LOG"

if grep -qE "SCRIPT ERROR|Parse Error|Compile Error" "$LOG"; then
	echo ""
	echo "FAILED — the run produced script errors (see above)."
	exit 1
fi

if [ "$status" -ne 0 ]; then
	echo ""
	echo "FAILED — runner exited with status $status."
	exit "$status"
fi

exit 0
