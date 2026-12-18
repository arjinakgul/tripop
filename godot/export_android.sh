#!/usr/bin/env bash
# Builds the Android release bundle for Google Play.
#
#   ./godot/export_android.sh            # writes build/android/tripop.aab
#   ./godot/export_android.sh --apk      # a debug APK to sideload on a phone
#   GODOT=/path/to/godot ./godot/export_android.sh
#
# Requires Godot 4.7.2 with matching export templates, the Android SDK and a
# JDK 17 (both set in Godot's Editor Settings -> Export -> Android).
#
# A release build is signed with the upload key. Its location and passwords are
# read from godot/android-signing.env, which is never committed:
#
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/absolute/path/tripop-upload.jks
#   GODOT_ANDROID_KEYSTORE_RELEASE_USER=tripop-upload
#   GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=...
#
# Bump version/code in export_presets.cfg (both Android presets) before every
# upload: Play rejects a version code it has already seen.
set -euo pipefail

GODOT="${GODOT:-godot}"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$PROJECT_DIR/.." && pwd)"
OUT_DIR="$REPO_DIR/build/android"
mkdir -p "$OUT_DIR"

echo "Godot:  $("$GODOT" --version)"

if [[ "${1:-}" == "--apk" ]]; then
	# Debug builds always use Google's test ad units and the debug keystore.
	"$GODOT" --headless --path "$PROJECT_DIR" --install-android-build-template \
		--export-debug "Android APK" "../build/android/tripop-debug.apk"
	echo "Done: $OUT_DIR/tripop-debug.apk  (adb install -r <that file>)"
	exit 0
fi

# A release must never ship with the plugin's sample AdMob app id: ads would be
# test ads forever and the real account would see no traffic.
if ! grep -q '^general/android/app_id="ca-app-pub-5415621372972301~' "$PROJECT_DIR/project.godot"; then
	echo "error: project.godot has no Android AdMob app id under [admob]." >&2
	echo "       Create the Android app in AdMob, then set general/android/app_id" >&2
	echo "       and the Android units in scripts/ads/admob_backend.gd." >&2
	exit 1
fi

SIGNING="$PROJECT_DIR/android-signing.env"
if [[ -f "$SIGNING" ]]; then
	set -a; source "$SIGNING"; set +a
fi
for name in GODOT_ANDROID_KEYSTORE_RELEASE_PATH GODOT_ANDROID_KEYSTORE_RELEASE_USER \
		GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD; do
	if [[ -z "${!name:-}" ]]; then
		echo "error: $name is not set (see the header of this script)." >&2
		exit 1
	fi
done

rm -f "$OUT_DIR/tripop.aab"
"$GODOT" --headless --path "$PROJECT_DIR" --install-android-build-template \
	--export-release "Android" "../build/android/tripop.aab"

[[ -f "$OUT_DIR/tripop.aab" ]] || { echo "error: no bundle was produced." >&2; exit 1; }
echo ""
echo "Done: $OUT_DIR/tripop.aab"
echo "Upload it in Play Console -> Testing or Production -> Create new release."
