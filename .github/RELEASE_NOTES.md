## HALLS OF POWER — macOS build

Universal `.app` (Apple Silicon + Intel) for macOS 11 or newer, built automatically by GitHub Actions with Godot 4.8.

### Run it

1. Download `HALLS_OF_POWER_macOS.zip` below and unzip it.
2. Move **HALLS OF POWER.app** to Applications (optional).
3. First launch: **right-click → Open** (or System Settings → Privacy & Security → *Open Anyway*). The app is ad-hoc signed, not notarized by Apple, so a normal double-click the first time will be blocked by Gatekeeper.
4. If macOS still objects, run this once in Terminal:
   `xattr -dr com.apple.quarantine "/Applications/HALLS OF POWER.app"`

### Controls

WASD move · mouse look · LMB light combo · RMB heavy · Q Hall Storm · Space dash · R snack · E pickup · Tab gear · Esc pause.

### Source

https://github.com/hyperjank/halls-of-power — the same project runs from source with Godot 4.8 (`project.godot`).
