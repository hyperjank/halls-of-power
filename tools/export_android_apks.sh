#!/usr/bin/env bash
# Build the HALLS OF POWER Android APKs (Retroid Pocket 6 + Anbernic RG477M).
#
# Both presets in export_presets.cfg are simple (non-Gradle) Godot 4.8 exports:
# the prebuilt android_debug.apk template is patched with the project data,
# zipaligned and signed with the Android debug keystore, producing installable
# arm64-v8a APKs (minSdk 24, targetSdk 36, gl_compatibility, landscape,
# immersive). Debug-signed APKs are for sideloading on the handhelds; a Play
# Store upload would need a release keystore + --export-release.
#
# Requirements:
#   * Godot 4.8 with the android_debug.apk / android_release.apk export templates
#   * JDK 17 (`java`/`keytool` — apksigner is a Java program)
#   * Android SDK containing build-tools/36.1.0 and platforms/android-36
#     (the exact versions Godot 4.8 validates against)
#   * ~/.config/godot/editor_settings-4.8.tres with
#       export/android/android_sdk_path = "<sdk>"
#       export/android/java_sdk_path   = "<jdk>"
#       export/android/debug_keystore  = "<debug.keystore>"  (password "android")
#     A debug keystore can be created once with:
#       keytool -genkeypair -keystore ~/.local/share/godot/keystores/debug.keystore \
#         -storepass android -alias androiddebugkey -keypass android \
#         -keyalg RSA -keysize 2048 -validity 10000 \
#         -dname "CN=Android Debug,O=Android,C=US"
#
# Environment overrides:
#   GODOT_BIN   Godot 4.8 editor binary (default: `godot` from PATH)
#   ANDROID_HOME / ANDROID_SDK_ROOT   Android SDK root (default: ~/Android)
#   JAVA_HOME   JDK whose bin/ is prepended to PATH for apksigner
#   OUTPUT_DIR  Where the APKs land (default: build/android)
#
# Usage: bash tools/export_android_apks.sh
set -euo pipefail

cd "$(dirname "$0")/.."

GODOT_BIN="${GODOT_BIN:-godot}"
ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android}}"
ANDROID_SDK_ROOT="$ANDROID_HOME"
OUTPUT_DIR="${OUTPUT_DIR:-build/android}"
export ANDROID_HOME ANDROID_SDK_ROOT

if [ -n "${JAVA_HOME:-}" ] && [ -d "$JAVA_HOME/bin" ]; then
  export PATH="$JAVA_HOME/bin:$PATH"
fi

if ! command -v java >/dev/null 2>&1; then
  echo "error: java not found — set JAVA_HOME to a JDK 17 install (apksigner needs it)" >&2
  exit 1
fi
if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [ ! -x "$GODOT_BIN" ]; then
  echo "error: Godot binary '$GODOT_BIN' not found — set GODOT_BIN" >&2
  exit 1
fi

# Godot 4.8 validates against build-tools/36.1.0; prefer it, else fall back to the newest install.
if [ -x "$ANDROID_HOME/build-tools/36.1.0/apksigner" ]; then
  BUILD_TOOLS="$ANDROID_HOME/build-tools/36.1.0"
else
  BUILD_TOOLS="$(ls -d "$ANDROID_HOME"/build-tools/* 2>/dev/null | sort -V | tail -1 || true)"
fi
if [ -z "${BUILD_TOOLS:-}" ] || [ ! -x "$BUILD_TOOLS/apksigner" ]; then
  echo "error: no Android build-tools with apksigner under $ANDROID_HOME/build-tools" >&2
  exit 1
fi
echo "Using Godot:      $GODOT_BIN"
echo "Using JAVA_HOME:  ${JAVA_HOME:-<PATH java>}"
echo "Using SDK:        $ANDROID_HOME"
echo "Using build-tools: $BUILD_TOOLS"

# Import once so textures/audio exist in .godot/imported (required for the PCK).
# The ETC2/ASTC texture variants used by Android are produced because
# rendering/textures/vram_compression/import_etc2_astc=true in project.godot.
if [ ! -d .godot/imported ] || [ -z "$(ls -A .godot/imported 2>/dev/null)" ]; then
  "$GODOT_BIN" --headless --path . --import
fi

mkdir -p "$OUTPUT_DIR"

# "export preset name|apk file name"
PRESETS=(
  "Android (Retroid Pocket 6)|HALLS_OF_POWER_rp6.apk"
  "Android (Anbernic RG477M)|HALLS_OF_POWER_rg477m.apk"
)

for entry in "${PRESETS[@]}"; do
  preset="${entry%%|*}"
  apk="$OUTPUT_DIR/${entry##*|}"
  echo "== Exporting preset '$preset' -> $apk"
  rm -f "$apk" "$apk.idsig"
  "$GODOT_BIN" --headless --path . --export-debug "$preset" "$apk"
  if [ ! -s "$apk" ]; then
    echo "error: '$preset' did not produce $apk" >&2
    exit 1
  fi

  # Verify the APK is a valid zip carrying the arm64 engine library + project data.
  # (Listing is buffered first: `unzip -l | grep -q` would trip `pipefail` via SIGPIPE.)
  LISTING="$OUTPUT_DIR/.$(basename "$apk").listing"
  unzip -l "$apk" > "$LISTING"
  grep -q "lib/arm64-v8a/libgodot_android.so" "$LISTING" \
    || { echo "error: $apk is missing lib/arm64-v8a/libgodot_android.so" >&2; rm -f "$LISTING"; exit 1; }
  grep -q "assets/project.binary" "$LISTING" \
    || { echo "error: $apk is missing assets/project.binary" >&2; rm -f "$LISTING"; exit 1; }
  rm -f "$LISTING"

  # Verify the debug signature so the APK actually installs on a handheld.
  APKSIGNER_OUT="$("$BUILD_TOOLS/apksigner" verify --verbose "$apk")"
  printf '%s\n' "$APKSIGNER_OUT" | grep -q "^Verifies$" \
    || { echo "error: $apk signature verification failed" >&2; exit 1; }

  "$BUILD_TOOLS/aapt2" dump badging "$apk" \
    | grep -E "^(package:|sdkVersion|minSdkVersion|targetSdkVersion|native-code|application-label:)" || true
  ls -lh "$apk"
done

echo "Android APKs ready:"
ls -lh "$OUTPUT_DIR"/*.apk
