#!/usr/bin/env bash
# Renders the real game under a virtual display and writes screenshots.
# Usage: GODOT=/path/to/godot ./run_visual_tests.sh [output-dir]
#
# Uses the GL compatibility renderer because the virtual framebuffer has no
# Vulkan; the shaders are plain canvas_item shaders, so they compile on both.
set -uo pipefail

GODOT="${GODOT:-godot}"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="${1:-/tmp/tripop-shots}"
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

# 2x the project's canvas. The virtual framebuffer has no GPU and every pixel is
# rasterised on the CPU, so drop to VISUAL_RES=390x844 on a slow host.
RES="${VISUAL_RES:-780x1688}"

rm -rf "$OUT_DIR"
LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe \
	xvfb-run -a -s "-screen 0 ${RES}x24" "$GODOT" --path "$PROJECT_DIR" \
	--rendering-method gl_compatibility --rendering-driver opengl3 \
	--resolution "$RES" res://tests/screenshot.tscn -- --out="$OUT_DIR" 2>&1 | tee "$LOG"
status=${PIPESTATUS[0]}

# The audio and V-Sync noise is expected under Xvfb and is not a failure.
grep -vE "ALSA|libpulse|snd_|V-Sync|2D MSAA|Condition \"status < 0\"|All audio drivers" "$LOG"

if grep -qE "SCRIPT ERROR|Parse Error|Compile Error" "$LOG"; then
	echo ""
	echo "FAILED — the run produced script errors (see above)."
	exit 1
fi

# Engine-level ERROR lines matter too. Everything filtered here is known noise
# from running headless under Xvfb with no sound card.
if grep -E "^ERROR:" "$LOG" \
	| grep -vE "audio|ALSA|ERR_CANT_OPEN|resources still in use at exit" >/dev/null; then
	echo ""
	echo "FAILED — the run produced engine errors:"
	grep -E "^ERROR:" "$LOG" | grep -vE "audio|ALSA|ERR_CANT_OPEN|resources still in use at exit"
	exit 1
fi

if [ "$status" -ne 0 ]; then
	echo ""
	echo "FAILED — screenshot run exited with status $status."
	exit "$status"
fi

exit 0
