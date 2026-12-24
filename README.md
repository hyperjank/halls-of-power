# HALLS OF POWER

A late-1990s PlayStation-styled 3D action RPG / campus-conquest game built with **Godot 4.8** (GL Compatibility renderer). 12 school territories plus a 12-territory After School remix chapter — hand-tuned arenas, platforming movement, and the whole-school war finale. Current release: **v3.2.0** — see [What's new](.github/RELEASE_NOTES.md).

You are the new kid at Pinecrest Middle School. You have no friends, no status, and a locker with a shelf — but you do have a meterstick. Fight through classrooms, hallways, the cafeteria, the gym, the library, the labs, the yard and the front office; collect loot, build a character, recruit classmates, defeat named schoolyard bosses, take the whole campus one oversized hallway at a time, then take on an After School remix chapter that revisits every arena at higher levels.

## Run it

```bash
cd halls-of-power
./run.sh
```

or directly:

```bash
DISPLAY=:0 "$HOME/.local/godot/Godot_v4.8-stable_linux.x86_64" --path . --resolution 1280x720
```

The game renders internally at **640×360** and upscales with nearest-neighbour filtering to a 1280×720 window. A window-manager/X display is required for rendering; `tests/ArenaTour.tscn` and the UI tests use the host's `DISPLAY=:0`.

### Play on macOS (no install)

Grab the latest universal `.app` (Apple Silicon + Intel) from **[Releases](https://github.com/hyperjank/halls-of-power/releases/latest)**:

1. Download `HALLS_OF_POWER_macOS.zip` and unzip it.
2. **Right-click `HALLS OF POWER.app` → Open** the first time (it is ad-hoc signed, not Apple-notarized, so a plain double-click is blocked by Gatekeeper). If macOS still refuses: `xattr -dr com.apple.quarantine "/Applications/HALLS OF POWER.app"`.
3. Play with mouse + keyboard as listed below.

The build is produced by `.github/workflows/macos-release.yml` on every `v*` tag using Godot 4.8 and the universal export preset in `export_presets.cfg`. To build it yourself on a Mac: install Godot 4.8 and its export templates, open `project.godot`, then **Project → Export → macOS → Export Project**. The workflow also uploads the zip as a workflow artifact on manual runs.

## Play on Steam Deck / Linux with auto-updates

**For a non-technical tester (Steam Deck, Desktop Mode):**

1. From the [latest release](https://github.com/hyperjank/halls-of-power/releases/latest), download **`HOP_Launcher.sh`** (single file) to your Desktop.
2. Right-click it → **Properties → Permissions → check "Is executable"** (or in Konsole: `chmod +x ~/Desktop/HOP_Launcher.sh`), then double-click it. It downloads the latest game into `~/.local/share/halls-of-power`, and **checks for updates and replaces the game automatically on every launch**. Your saves and settings are kept.
3. Optional: run `./HOP_Launcher.sh --install-shortcut` once to create a Desktop + app-menu icon; in Steam, **Add a Non-Steam Game → Browse** to `~/Desktop/HALLS OF POWER.desktop` to launch from Gaming Mode.

The launcher needs `curl` plus `unzip` (or `python3`); both ship with SteamOS. It works offline using the installed copy, writes `~/.local/share/halls-of-power/launcher.log`, and shows KDE/zenity notifications if available. It launches **fullscreen automatically on Steam Deck** (1280×800 screen or Deck DMI/env, plus the launcher always passes `--fullscreen` unless `--windowed`; F11 or Alt+Enter toggles anywhere; `--windowed` forces a 1280×720 window). The title screen shows the real version/platform bottom-left, e.g. `V1.6.0 // LINUX`. Native gamepad controls are built in: left stick move, right stick camera, **A** light, **X** heavy, **Y** Hall Storm, **B** dash, **LB** snack, **RB** interact, **Start** pause; menus navigate with D-pad/left stick + A/B. In Steam, set the non-Steam shortcut's controller layout to **Gamepad** so the Deck sends native gamepad input (or use the trackpads/touchscreen as mouse).

**Manual Linux launch:** unzip `HALLS_OF_POWER_linux.zip`, `chmod +x HALLS_OF_POWER.x86_64`, run it.

### Android handhelds: Retroid Pocket 6 and Anbernic RG477M

Debug-signed arm64 APKs are attached to every release:

- **Retroid Pocket 6:** `HALLS_OF_POWER_rp6.apk` (package `io.github.hyperjank.hallsofpower.rp6`)
- **Anbernic RG477M:** `HALLS_OF_POWER_rg477m.apk` (package `io.github.hyperjank.hallsofpower.rg477m`)

Copy the APK to the device, open it in the Files app and allow **Install unknown apps** for that file manager. Both are minSdk 24 / targetSdk 36, landscape, GL Compatibility, and use the built-in gamepad mapping (left stick move, right stick camera, A light, X heavy, Y Hall Storm, B dash, LB snack, RB interact, Start pause; D-pad + A/B in menus). F11/Alt+Enter is desktop-only; use the system back gesture/button to exit.

APKs are built by `tools/export_android_apks.sh` locally and by the release workflow (JDK 17 + Android SDK platform-36/build-tools 36.1.0). The app checks GitHub Releases on launch and opens the matching latest APK when a newer version exists (Android requires you to confirm the install); the title screen also shows an UPDATE button.

## Controls

**Movement / platforming:** WASD move, mouse camera, **Space = jump**, **Space in air = double jump**, **jump into a wall = wall jump**, **jump at a ledge/desk/locker = auto-mantle**, **Shift = sprint**, **C = dash** (was Space; Space is jump now), **V = toggle Heelys** (low-friction rolling, 1.5× top speed, long glide), **Left click = light**, **Right click = heavy**, **Q = Hall Storm**, **E = interact**, **R = snack**, **I/TAB = gear**, **ESC = pause**. On gamepad: left stick move, right stick camera, **A = jump** (double/wall jump, auto-mantle), **RT = basic/light attack**, **X = heavy attack (airborne = ground slam)**, **Y = Hall Storm**, **B = dash (air dash too; with Heelys = dash tackle)**, **LT = sprint**, **L3 = toggle Heelys** (rolling stance + wheels, quick carves, modest coast), LB snack, RB interact, Start pause, Back gear. Desks, tables, lockers, bookshelves and bleachers are solid and climbable — no more walking through furniture.

| Input | Action |
|---|---|
| `WASD` | Move (camera-relative) |
| Mouse | Orbit camera; wheel zooms |
| `LMB` | Light attack — chain three swings |
| `RMB` | Heavy 360° crowd-breaker — staggers elites/bruisers and interrupts leader windups |
| `Q` | **HALL STORM** special — costs HYPE (default 60; breaks Prefect guards) |
| `Space` | Dash with brief invulnerability |
| `R` | Eat a snack — heals 35% max HP (1 per battle, +1 with cafeteria) |
| **Steam Deck / gamepad** | Left stick move · right stick camera · A light · X heavy · Y Hall Storm · B dash · LB snack · RB interact · Start pause · menus: D-pad/stick + A/B |
| `E` | Pick up nearby loot (walk over items/money to auto-collect) |
| `Tab` / `I` | Gear, backpack, training and attribute points (pauses a battle) |
| `C` | The Crew — companions, perks, gifted gear and active roster |
| `Esc` | Pause in battle; closes overlays |
| `F12` | Save a screenshot to `user://screenshots/` |

Campaign map: click a territory node to inspect it, double-click or press **DEPLOY** to fight. Captured territories can be replayed as **Skirmish** runs for reduced rewards.

## What is in the game

- **Tactical combat (Dynasty Warriors-flavoured):** third-person camera, three-hit light combo, 360° heavy attack, HYPE special, dash, hitstop, knockback, hit flashes, combo counter, crowd-control and wave-based fights. Late battles field **100+ enemies across three waves** with up to **~60 simultaneously active** (64-actor crowd cap with streamed reinforcements), while early territories stay skirmish-sized. Boss waves keep their tuned elite adds, and clearing a wave restores 18% max HP.
- **Weapon traits & status effects:** every weapon base has a build-defining trait — Steady Hand (meterstick), Precision (ruler), Paper Cuts bleed (spork), Heavy Hands knockback (dodgeball), Scholarly +XP (encyclopedia), Giant Slayer vs Prefects/leaders (plunger), Wide Sweep arc (broom), Foamed slow (extinguisher), Showman HYPE (hall pass), Splashdown AoE (lunch tray), Rally attack speed/HYPE (tennis racket) and Armor Break vulnerability (stapler). Enemies carry Bleed, Slow and Exposed timers with popups; the inventory detail shows each weapon's trait.
- **Whole-school finale:** the Auditorium territory is an ~80 × 59 m connected campus (57 × 42 m base scaled 1.4×) — courtyard + exterior stairwell, locker hallway, classroom/arts wing, gymnasium + aux gym, stage auditorium and cafeteria — with zone floors, roofs, banners, props and 23 spawn points.
- **Combat poise & pacing:** light jabs no longer interrupt enemy windups — the combo finisher staggers Hall Monitors, heavies/specials crack Bully/Prefect poise, and only a heavy interrupts a leader's windup. At most three melee enemies commit to a windup at once (others circle), HUD `!` markers warn of incoming swings, and Prefects carry a blue guard pip. Player numbers were pulled down across HP, weapon scaling, combo/heavy damage, Hall Storm (cost 60, 3×0.82) and snack healing (35%); enemy HP/damage scaling was raised to compensate.
- **Enemies & leaders:** four archetypes — Hall Monitor (melee), Playground Bully (slow bruiser), Dodgeball Sniper (kiting ranged; from level 10 its throws bounce once off walls) and Honor Prefect (elite double-striker that **guards frontal light attacks** for 22% damage — a heavy/Hall Storm, three sustained blocked hits, or a flank breaks the guard) — plus twelve named leaders with telegraphed **ground slam**, **charge lane** and **dodgeball volley** abilities, half-health reinforcements and a **22%-HP enrage phase** (faster, shorter cooldowns).
- **School story & voices:** each territory opens with a Principal Powers loudspeaker announcement; the six classmates have rotating wave barks, KO last words, bench/gift reactions; enemies pop up petty offenses on hit (`VISIBLE SOCKS`, `RULE 14-P`); Officer Marge stops after each charge to write herself a ticket.
- **The Crew:** six named classmates — each with a unique character model, personality, quote, passive squad perk and a giftable gear slot. Open **THE CREW** from the campaign sidebar or with `C`; activate up to five, and extra squad slots fill with walk-ons. Companions follow you, fight, go down briefly and get back up. New classmates unlock by capturing Little Playground, the Gym, the Art Room and the Computer Lab.
- **Progression (Diablo/Borderlands-flavoured):** levels, four allocatable attributes, 32 equipment bases across four slots (12 weapon models), five rarities, fifteen affixes, rarity/affix name generation, item power comparison, loot beams, money, a scaling Mystery Locker and a legendary Golden Hall Pass.
- **Inventory character preview:** the Gear screen renders a live rotating 3D New Kid in your equipped gear; selecting a weapon in the bag previews it in their hand (`TRYING // …`).
- **Inventory & economy tools:** **EQUIP BEST** (one click upgrades every slot to your strongest piece), **SELL JUNK** (clears every spare weaker than what you wear, keeping real sidegrades and upgrades), **TRAIN +1** (spend lunch money to permanently add 8% to every stat on an item, five times) and a scrollable item inspector so long names and perk lists never push buttons off-screen.
- **Strategic campaign (Total War-lite):** twelve territories across four chapters, four factions, an illustrated campus map with adjacency + requirement gating, per-territory rewards and permanent bonuses that change tactical stats (more snacks, allies, XP, loot luck, special power, move speed, crit, armor and more).
- **Presentation:** all-procedural PS1 look — low-poly vertex-coloured character kits assembled and animated procedurally, a custom unshaded shader with hand-rolled vertex lighting, perspective-correct UVs (affine swimming disabled after playtest feedback), softened clip-space vertex snapping, mip-mapped nearest sampling, a gentle saturation/contrast grade, 5-bit Bayer-dithered colour and distance fog, 64px tiling textures, a 512×256 painted sky, thirteen hand-built arena layouts (the finale is a full 57×42 m school campus), upright swing sets, raised ground overlays to stop z-fighting, and a full custom-drawn UI.
- **Save/load:** one JSON campaign slot (`user://save_campaign.json`) auto-saved on campaign creation, territory capture, equipment changes, victory and defeat.

## Repository layout

```
project.godot            Godot project (autoloads, input map, rendering)
scenes/Main.tscn         Entry scene (everything else is assembled in code)
scripts/
  Main.gd                Screen flow: title ↔ map ↔ battle ↔ result ↔ ending; overlays
  autoload/              GameData (JSON + loot roller), Game (save/progression), Assets, Audio
  battle/                Player, Enemy, Ally, Actor, CharacterModel, BattleController, ArenaBuilder,
                         BattleHUD, LootPickup, DodgeballProjectile, Fx, character_model
  strategy/              StrategyScreen (campaign map + side panel + modal cards)
  ui/                    TitleScreen, InventoryUI, ResultScreen, PauseMenu, EndingScreen
  util/                  GeoBuilder (procedural geometry bucket), UIKit (UI styles)
data/                    items.json, enemies.json, territories.json, encounters.json
assets/                  generated GLBs, textures, audio, fonts, shaders
tools/                   procedural asset generators (Blender, textures, audio) + build script
tests/                   automated playtests and visual QA scenes
screenshots/             verification captures
docs/                    ARCHITECTURE.md, ASSET_PIPELINE.md
DEVELOPMENT.md           current state, bugs, decisions, next priority
TODO.md                  prioritized backlog
```

## Tests & asset pipeline

```bash
# regenerate every asset (Blender 5.x + Python 3 with numpy)
./tools/build_assets.sh

# import assets headlessly
GODOT="$HOME/.local/godot/Godot_v4.8-stable_linux.x86_64"
$GODOT --headless --path . --import

# full vertical-slice flow test (story card → battle → result → map → save/load)
DISPLAY=:0 $GODOT --path . res://tests/FlowTest.tscn

# UI flows: ending card, complete map, Mystery Locker, inventory, title Continue
DISPLAY=:0 $GODOT --path . res://tests/UiFlowTest.tscn

# manual-input paths (no autopilot): mouse look, WASD, attacks, dash, special, snack, TAB/ESC
DISPLAY=:0 $GODOT --path . res://tests/InputTest.tscn

# inventory/economy/crew: EQUIP BEST, SELL JUNK, TRAIN upgrade, crew roster, perks, gifts
DISPLAY=:0 $GODOT --path . res://tests/FeatureTest.tscn

# Room 1A wall-seam and texture-warping regression
DISPLAY=:0 $GODOT --path . res://tests/BoundsTest.tscn

# whole-campaign autoplay (all 12 territories + ending); takes several minutes
DISPLAY=:0 $GODOT --path . res://tests/CampaignTest.tscn

# visual QA: every arena in turn (13 layouts + campus cutaway)
DISPLAY=:0 $GODOT --path . res://tests/ArenaTour.tscn

# companion models lineup + in-battle crew model/group regression + finale autoplay
DISPLAY=:0 $GODOT --path . res://tests/CrewLineup.tscn
DISPLAY=:0 $GODOT --path . res://tests/CrewBattleTest.tscn
DISPLAY=:0 $GODOT --path . res://tests/CampusBattleTest.tscn

# guided screenshots via dev flags
DISPLAY=:0 $GODOT --path . -- --dev-screen=strategy --dev-shot=ui_strategy
DISPLAY=:0 $GODOT --path . -- --dev-battle=rm101 --dev-shot=battle_rm101 --dev-delay=6
```

See `docs/ARCHITECTURE.md` for design decisions and how to add content, and `docs/ASSET_PIPELINE.md` for the repeatable Blender/texture/audio workflow.

## Content integrity

`python3 tools/validate_content.py` is a hard gate (run in CI before every export and at the end of `tools/build_assets.sh`). It fails on any dangling reference: item weapon models, character kits, props, texture buckets, sound/music names, weapon traits, layout ids, summon archetypes, encounter ids, weapon-scale keys, or imported GLB remaps. No more "item says spork, model missing" gaps.

