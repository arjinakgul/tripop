#!/usr/bin/env bash
# Generates the Xcode project for an App Store build.
#
#   ./godot/export_ios.sh              # writes to build/ios/
#   GODOT=/path/to/godot ./godot/export_ios.sh
#
# Requires Godot 4.7.2 with the matching export templates installed
# (Editor -> Manage Export Templates -> Download and Install).
#
# Godot cannot produce an .ipa off macOS, so this always emits an Xcode project.
# Open it, select "Any iOS Device", Product -> Archive, then distribute to App
# Store Connect from the Organizer.
set -euo pipefail

GODOT="${GODOT:-godot}"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$PROJECT_DIR/.." && pwd)"
OUT_DIR="$REPO_DIR/build/ios"

echo "Godot:  $("$GODOT" --version)"
echo "Output: $OUT_DIR"
echo ""

# A stale export directory can leave orphaned files in the Xcode project.
rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

"$GODOT" --headless --path "$PROJECT_DIR" \
	--export-release "iOS" "../build/ios/tripop.xcodeproj"

echo ""
echo "Done. Next:"
echo "  open $OUT_DIR/tripop.xcodeproj"
echo "  Any iOS Device -> Product -> Archive -> Distribute App"
