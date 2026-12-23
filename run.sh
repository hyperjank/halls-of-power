#!/usr/bin/env bash
# Launch HALLS OF POWER with the local Godot 4.8 binary.
set -euo pipefail
cd "$(dirname "$0")"
GODOT_BIN="${GODOT_BIN:-$HOME/.local/godot/Godot_v4.8-stable_linux.x86_64}"
if [ ! -x "$GODOT_BIN" ]; then
  GODOT_BIN="$(command -v godot4 || command -v godot || true)"
fi
if [ -z "$GODOT_BIN" ]; then
  echo "Godot 4.8 not found. Set GODOT_BIN to your Godot executable." >&2
  exit 1
fi
exec "$GODOT_BIN" --path . --resolution 1280x720 "$@"
