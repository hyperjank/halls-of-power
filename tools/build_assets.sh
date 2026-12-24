#!/usr/bin/env bash
# Rebuild all HALLS OF POWER generated assets from source:
#   textures -> weapons/props/character GLBs -> audio -> Godot import.
set -euo pipefail
cd "$(dirname "$0")/.."

echo "==> textures"
python3 tools/gen_textures.py

echo "==> weapon + prop GLBs (Blender)"
blender -b --python tools/blender_build_assets.py -- weapons
blender -b --python tools/blender_build_assets.py -- props

echo "==> character kits (Blender)"
blender -b --python tools/blender_build_assets.py -- chars

echo "==> audio"
python3 tools/gen_audio.py

GODOT_BIN="${GODOT_BIN:-$HOME/.local/godot/Godot_v4.8-stable_linux.x86_64}"
if [ -x "$GODOT_BIN" ]; then
  echo "==> Godot import"
  "$GODOT_BIN" --headless --path . --import
fi
echo "Asset build complete."

# Fail the asset build if any model/texture/prop/audio/data reference has a gap
python3 tools/validate_content.py
