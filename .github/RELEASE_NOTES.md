## HALLS OF POWER — macOS build

Universal `.app` (Apple Silicon + Intel) for macOS 11 or newer, built automatically by GitHub Actions with Godot 4.8.

### What's fixed in v1.1.1

- **Feet no longer sink into outdoor/gym floors:** ground overlays are now only 1–5 cm above the collider plane after layout scaling (asphalt 3.5 cm, lawn 1.6 cm, gym court paint ≤2.8 cm, library strips 1.2 cm, auditorium runner 1.5 cm). Boss telegraph rings (7.5 cm) and charge lanes (6.5 cm) now sit clearly above every visual floor, and character blob shadows were raised to stay visible.
- **TRAIN +1 preserves Hype Regen:** `hype_regen` was missing from the float-stat list in `Game.upgrade_item`, so it rounded to 0 on upgrade. It now scales correctly like every other fractional stat (regression-tested in `FeatureTest` + new `GroundHeights` check).

### What's new in v1.1 (playtest update)

- **Bigger arenas:** every non-tutorial level is 1.35–1.75× larger (footprint, colliders, spawns, fog, camera range) for a stronger conquest feel.
- **Visual polish:** colour-grade pass, mip-mapped nearest textures, richer lawn texture, fixed grass/asphalt z-fighting (no more tile flicker), upright swing sets, and weapons that point outward instead of back at your character.
- **Inventory & economy:** **EQUIP BEST**, **SELL JUNK**, **TRAIN +1** upgrades (spend lunch money for +8% stats, up to +5) and a scrollable item inspector so long names/perk lists never run off-screen.
- **The Crew:** six named classmates with personalities, battle quotes, passive squad perks and giftable gear; open with **CREW** or `C`, activate up to five.
- **Wall rules:** allies now use line-of-sight like enemies/player — nobody fights through solid walls. (Fix also included since v1.0.0: Room 1A wall-crack seal.)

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
