# Architecture & Design Decisions

## Technology choice: Godot 4.8 (GL Compatibility)

Both candidates were evaluated against the real requirements: third-person controller + camera, dozens of active articulated NPCs, collision physics, low-poly GLB asset pipeline, shaders, audio, UI, save/load and fast iteration.

- **Godot 4.8** was chosen because it ships the 3D renderer, physics, import pipeline (GLB → Mesh/Scene), audio server, input mapping, viewport scaling and a scene/runtime that runs headlessly for tests. The **GL Compatibility** renderer is fast on the target GTX 1070 Ti, runs under Xvfb/X11, and gives us full control through a custom unshaded shader. The 640×360 viewport with nearest filtering and `window/stretch/mode="viewport"` gives an authentic fixed-resolution presentation for free.
- **raylib** was rejected: it would have required hand-rolling model import, skinning/animation, a physics broadphase, audio mixing, UI widgets and text layout — an engine project rather than a game project. Nothing about HALLS OF POWER needed custom engine code.

Godot 4.8 was downloaded to `~/.local/godot/Godot_v4.8-stable_linux.x86_64`; no editor is required at runtime. Everything is built from code (one tiny `Main.tscn`), which keeps diffs reviewable and avoids binary scene conflicts.

## Autoloads

| Autoload | File | Responsibility |
|---|---|---|
| `GameData` | `scripts/autoload/game_data.gd` | Loads all JSON, resolves bases/rarities/affixes/factions/territories, scales enemies and rolls items. No persistent state. |
| `Game` | `scripts/autoload/game.gd` | Persistent campaign state, save/load, derived stats (`get_stats`), bonuses from owned territory, XP/levels, equipment and inventory operations, Mystery Locker. |
| `Audio` | `scripts/autoload/audio.gd` | Pooled SFX players, crossfading looping music (campaign/battle/boss), UI sounds. |
| `Assets` | `scripts/autoload/assets.gd` | Texture/font/GLB caches, PS1 shader material factory, prop/weapon spawning, character part-kit lookup, FX sprite materials. |

## Screen flow (`scripts/Main.gd`)

```
TitleScreen ──NEW──▶ Game.new_game() ─▶ StrategyScreen (+ story card on first run)
     │ CONTINUE ──▶ Game.load_game() ─▶ StrategyScreen
     ▼
StrategyScreen ──DEPLOY──▶ BattleController (added to WorldRoot)
                               │ battle_won(summary) ─▶ ResultScreen (victory) ─▶ StrategyScreen / EndingScreen
                               │ battle_lost(summary) ─▶ ResultScreen (defeat)  ─▶ retry / retreat / title
Overlay stack (children of UILayer, z-order): Title < Strategy < Result < Pause < Ending < Inventory
```

- `Main` runs with `PROCESS_MODE_ALWAYS` so global hotkeys (TAB, ESC, F12) work while the tree is paused for an overlay.
- Battle pauses use `get_tree().paused = true`; `BattleHUD`, `InventoryUI`, `PauseMenu`, `ResultScreen` and `Main` are `ALWAYS` so they keep rendering/animating under pause.
- `world_root.visible` is `false` on strategy screens (the map is opaque 2D art) and `true` for the 3D title diorama and battles. Each battle brings its own `WorldEnvironment` and camera; the title camera is set current again when returning to the title.

## Tactical layer

### Actors (`Actor` → `Player`, `Enemy`, `Ally`)

- All actors are `CharacterBody3D` on collision layer 2, mask 1: **actors never collide with each other**, only with world collision. This keeps 20+ enemy hordes fluid; knockback/overlap are handled by AI ring slots and a soft separation vector computed every 0.15 s.
- `Actor` owns health, defense reduction, knockback velocity, stun, invulnerability window, hit flash, model and death cleanup. `take_damage()` applies defense, guard-break-aware knockback and stun scaling.
- **Player** (`player.gd`) is a small state machine: `NONE / LIGHT / HEAVY / SPECIAL`, plus dash timer. Light combo cycles through three timings/multipliers, heavy is a 360° hit chargeable only from neutral (1.9× damage, interrupts leader windups), special spends 60 HYPE (less with gear/bonuses) and pulses three radial hits at 0.82× damage each (breaks Prefect guard). Light jabs pass only 0.06 stun, the third light 0.22, heavy 0.45, special 0.26. Snack heals 35%. Inputs are buffered for 0.24 s. Attacks do soft auto-facing and target snapping. HYPE comes from hits/kills, small passive regen and gear. Camera is a separate top-level `CameraRig` (pivot → `SpringArm3D` → `Camera3D`) that follows the player and orbits with mouse yaw/pitch/zoom.
- **Player autopilot** (`autoplay=true`): used by tests and demo footage. It chases the nearest enemy, maintains light pressure, weaves in heavies/specials/snacks when worthwhile, dashes out of leader telegraph danger zones (from `BattleController.danger_escape_dir`) and trails the camera behind the player. In `classroom_wing` (the only multi-room arena split by walls) it routes through the lobby opening and the two classroom doorways instead of beelining into walls. Manual input and autopilot share the same state machine and combat functions.
- **Enemy** (`enemy.gd`) is data-driven from `data/enemies.json`:
  - `melee` heads for a ring slot around its target (angle derived from a per-enemy slot angle, slowly rotating) to surround without stacking; winds up, checks distance + arc at the strike frame, recovers.
  - `bruiser` is slower with longer windup, higher knockback and resistance.
  - `ranged` keeps distance, strafes, checks a chest-height ray for line of sight, winds up and launches a `DodgeballProjectile`; if crowded it backs off.
  - `elite` (`prefect`) chains a quick second strike.
  - **Combat poise & initiative:** enemy `interrupt_threshold` is 0.18 (monitor), 0.22 (elite), 0.24 (bruiser), 0.40 (leader); stun above it cancels `windup`/`ability_windup`. `BattleController.request_attack_token` limits melee windups to 3 at once. Prefects (`role == elite`) block frontal hits for 22% with no stagger; each blocked hit chips `guard_chip` by 0.12 (decays 0.10/s) and three chips or a ≥0.3 `guard_break` hit open them for `guard_broken_t = 2.8 s`. Leaders enrage below 22% HP (+10% speed, cooldown ×0.85, ability cooldown ×0.80, windup ×0.94). Enemy non-leader projectiles bounce once off geometry at level ≥ 10. HUD draws a `!` over winding enemies and a blue pip for guarded Prefects.
- **Leaders** add telegraphed abilities driven by JSON: `slam` (red ground ring, radius 3.8 m AoE), `charge` (red lane rectangle, ~9.8 m rush with contact damage per target) and `volley` (five-projectile fan). Telegraphs also register `danger_zones` so the autopilot can evade. At a configurable health threshold leaders summon reinforcements once. Damaging a leader/elite during a windup interrupts it only if stun exceeds a resistance threshold (0.11 s normal, 0.22 s leaders).
  - AI decisions run at ~7–8 Hz (`think_timer`), movement/animation every physics frame. Targets are re-picked every 1.8–3.2 s with a bias toward the player (leaders nearly always prefer the player).
- **Ally** (`ally.gd`): targets the best enemy near the player, follows in a loose formation otherwise, attacks with a simple windup/recover loop. Defeated allies go down for 9 s and revive at 50% HP instead of being permanently lost. Count = 2 + territory bonuses (cap 5). Melee and special hits (player and enemy) check a chest-height ray against layer-1 wall colliders, so nobody swings through solid walls; ranged attacks, leader ability starts and enemy health-bar anchors use the same line-of-sight test.

### BattleController (`battle_controller.gd`)

- Built per battle: loads territory + encounter, calls `ArenaBuilder.build()`, adds environment + floor collider, creates HUD, player, allies, then runs wave state (`intro → fighting ⇄ between_waves → won/lost`).
- Waves spawn from layout-specific spawn points, filtered to be at least ~5.5 m from the player and 1.5 m apart, with fallbacks. Final waves spawn the territory's named leader at the spawn point farthest from the player.
- Tracks `territory control %` = (kills + 5 for leader) / (all planned units + 5 per leader), capped at 98% until victory.
- **Loot:** kill XP goes through `Game.gain_xp` immediately; money always drops a small pickup; equipment rolls on archetype `loot_chance` × luck; leaders roll one guaranteed `guaranteed_rarity+` item, a money burst and a 55% extra roll. On victory, uncollected loot is swept up automatically, then `Game.capture_territory()` applies ownership/bonus, victory XP/money and a first-clear reward item are granted, stats/playtime are recorded and the game auto-saves. `battle_won` carries a rich `summary` dict for the result screen.
- **Bounds safety:** in `classroom_wing` the hallway (x ±10.15) is wider than the classroom (x ±8); the wall at z=-2 that joins them stopped at x=±8.1, leaving ~2 m cracks at either end of the hall onto the outer floor slab. Both seams are now sealed with real wall pieces (`x -10.15..-8.1` and `8.1..10.15`). As a failsafe for every layout, `BattleController` returns the player to `player_spawn` if they drop below y=-3 or leave `arena_bounds` by more than 1.5 m.
- **Camera safety:** the SpringArm (`collision_mask = 1`) collides with outer walls, ceilings and **doorway headers** (the headers above the classroom/nook openings are real colliders). Without header collision the boom could rise through a doorway opening and park inside the visual header, filling the screen with wall — caught by `CameraDebug` and fixed.
- **Feedback:** `add_shake` drives camera offset noise; `request_hitstop` scales `Engine.time_scale` to 0.1 for 30–65 ms and restores the previous scale (so test/dev 2× speed survives). FX are fire-and-forget nodes from `Fx`.
- **Danger zones:** `{kind: circle| lane, pos / from+to, radius, until, source}` kept in battle time and removed when leaders die.

### HUD (`battle_hud.gd`)

A single custom-drawn `Control` (no Control tree) at 640×360: player panel (level, HP, XP, HYPE with cost notch, snacks, weapon name), objective/control tracker, boss bar, radar of the arena (enemies, leader, allies, loot, player arrow), world-anchored enemy health bars for damaged enemies/leaders (hidden when a wall blocks line of sight), combo counter with ranks, loot/event feed, wave/boss banners, centre messages, loot prompt, low-health vignette, hurt/gold/deny flashes and a hint line. All shadows/alignment are computed explicitly in `_text`.

### Arena building (`arena_builder.gd`, `util/geo_builder.gd`)

- `GeoBuilder` accumulates quads/boxes/world-space UVs/per-face vertex colours and commits one `ArrayMesh` per texture bucket (floor, wall, trim, ceiling, glow…) — a whole arena is typically < 15 draw calls for architecture, plus GLB props and actors.
- Textures are the material identity; variation comes from per-face baked colour shading. Lighting is done in the shader, not by Godot lights.
- `ArenaBuilder.Ctx` wraps: texture buckets, prop placement, wall slabs with matching colliders, block colliders, ceiling, window in a wall (X or Z), wainscot, light panels, tree/fence helpers and `commit_all()`.
- Each layout is scaled uniformly at build time by `LAYOUT_SCALE` (1.0 for the tutorial `classroom_wing`; 1.35–1.75 for the rest). Scaling `c.root` scales geometry, props and colliders together, while `ArenaBuilder.build()` rescales player/ally/spawn markers, `bounds`, `hero_center`, `ceiling_h` and `fog_start/fog_end`; actors stay normal size, giving bigger-feeling rooms without touching per-layout coordinates. Autopilot doorway routing is intentionally only for the unscaled `classroom_wing`.
- Twelve layout functions build: `classroom_wing` (hero vertical slice: classroom + hallway + lobby), `hallway` (corridor + trophy atrium), `playground`, `cafeteria`, `art_room`, `gym`, `library`, `computer_lab`, `science_lab`, `admin`, `schoolyard`, `auditorium`.
- Colliders are only outer walls/ceilings and large fixtures (bleachers, bookshelves, serving counters, filing cabinets, hoops, bleachers, stage). Table/desk/easel clutter is deliberately non-colliding to keep horde movement fluid. The admin reception counter was made non-colliding after autoplay found a ranged enemy boxed into its U-shape.
- Each layout supplies: `layout`, `indoor`, shader params (sun/ambient/fog), `bounds` (Rect2 in x/z for radar, clamping, spawn sanity), `player_spawn`, `ally_spawns`, `spawn_points`, `center`.

### Inventory, economy & crew systems

- **EQUIP BEST (`Game.equip_best`)** walks every equipment slot, picks the highest `item_power` item in the inventory and equips it if it beats the current piece by >0.2%.
- **SELL JUNK (`Game.sell_junk`)** sells every unequipped item whose power is not above the equipped piece for its slot (sidegrades/upgrades stay, everything weaker is converted to lunch money at the same 45% rate as manual selling). Returns `{count, money}`.
- **TRAIN (`Game.upgrade_item` / `GameData.upgrade_cost`)** is the money sink: up to `MAX_UPGRADE = 5` levels per item; each level costs `(22 + level·9 + power·0.28) × rarity.mult × (1 + 0.8·upg)` and multiplies every stat by 1.08 (float stats keep decimals; integer stats round). Items display `+N` via `GameData.display_name`; the bag/detail/result/locker displays use it. This makes late-game money useful beyond Mystery Lockers.
- **Inventory detail overflow:** the right-hand item column in `InventoryUI` is a `ScrollContainer` around the name/stats/comparison/flavour body, with the EQUIP/SELL and TRAIN rows pinned underneath; long legendary names and 4-affix stat lists scroll inside the panel instead of pushing buttons off-screen. The Mystery Locker popup wraps names at 410×258.
- **Crew (`data/crew.json`, `CrewUI`, Game crew state, Ally integration):** six companions with name, role, unlock condition (`start`, or a territory id), colour, tagline, battle quote, one squad perk (`perk_key`/`perk_value`) and a gifted-gear slot. Save state adds `crew_active` and `crew_gear` (default `["milo","priscilla"]`, `{}`). Up to five active; `Game.get_bonuses()` adds active perks into the same bonus dictionary as territories (hype_gain, xp_bonus, damage_pct, max_hp, crit, loot_luck). `Game.gift_companion`/`auto_gift_best` move an unequipped spare item (never a player upgrade) from the bag to a companion; power converts to `+0.4%/pt` ally damage and `+0.6%/pt` ally HP via `companion_combat_bonus`, applied in `Ally.setup_ally`. `BattleController` fills ally slots with active companions first, then walk-ons; the first companion's quote is sent to `BattleHud.quick_feed`. `CrewUI` is opened from the campaign sidebar button, the `C` key, or from the pause menu path (C when paused, returns to pause on close).
- **Mipmaps & grade:** texture `.import` files enable mipmaps and the shader samples with `filter_nearest_mipmap`, removing distant shimmer on grass/asphalt; overlays (inner lawn, court pad, lines, hopscotch, keys) sit 7–16 cm above the base floor rather than 2–4 cm to rule out z-fighting. The fragment shader ends with a mild saturation (×1.10) and contrast (×1.07) grade. Grass was re-authored with two scales of clumpy noise and darker/lighter blade pixels.

## Strategic layer (`StrategyScreen`)

- One custom `Control`: campus illustration (lawn, building footprints, paths, trees, compass), pulsing region blobs around nodes, connection lines coloured by ownership/open state, node medallions (check mark = held, level number = hostile, padlock = locked), name + level/status labels with side overrides to avoid collisions, legend and a top bar (logo, chapter context, held count, lunch money, level, slim XP bar).
- Sidebar is a rebuilt `VBox` of labels + cards for the selected territory: chapter/badge, name/subtitle, faction chip + enemy level, description, intel, reward card, territory bonus card, boss line, deploy/skirmish/locked button, reason when locked, gear + Mystery Locker row, title/save/quit.
- **Availability:** a territory is open iff all `requires` are owned and it is a `start` territory or connected to an owned one. `Game.next_recommended()` picks the lowest-level open front. Chapters are cosmetic groupings over the same data; capturing the first territory of grades 2–4 raises that chapter's intro card once.
- **Territory bonuses** are aggregated in `Game.get_bonuses()` and flow into `get_stats()`: max HP, damage %, armor, crit, move speed, attack speed, lifesteal, HYPE gain/regen, special power/cost, loot luck, XP bonus, snacks per battle, ally cap. Admin additionally grants an immediate attribute point.
- Modals (story intro, chapter card, Mystery Locker item card) share `_make_modal_base()`.

## Progression & economy

`Game.get_stats()` is the single source of truth for combat numbers:

```
might/grit/focus = allocated attribute + gear flat bonuses; speed = allocated only
max_hp    = 70 + 12·(level-1) + 7·grit + gear.max_hp + bonus.max_hp
damage    = weapon.stats.damage × (1 + 0.055·might + gear.damage% + bonus.damage%)
attack_rate = weapon.attack_rate × (1 + 0.02·speed + gear/bonus attack speed)
crit      = 4% + 1.2%·focus + gear/bonus (cap 75%); crit multiplier = 1.75 + 0.01·focus
armor     = gear/bonus armor; reduction = armor / (armor + 45) (cap 65%)
move speed= 5.4 + 0.07·speed + flat gear/bonus move_speed
special   = 50 × (1 − gear/bonus special cost reduction); power multiplier from gear/bonus
hype gain = 1 + 0.025·focus + gear/bonus; regen = 1.4 + 0.05·focus + gear/bonus
allies    = min(5, 2 + bonus allies); snacks = 1 + bonus snacks
xp_mult   = 1 + gear.xp% + bonus.xp%;  loot_luck = gear + bonus
```

- **XP curve:** `160 + 170·(level−1)` per level, +2 attribute points per level. Kill XP is scaled to 50% before the level curve and territory reward XP/money were scaled to 60%; territory rewards are the main progression driver. XP multipliers from gear/territories apply to everything.
- **Horde scale & streaming:** `BattleController._horde_count` grows weak mobs with territory level (`hall_monitor ×(1+0.30·(L−1))`, `bully ×(1+0.10·(L−1))`, `dodgeballer ×(1+0.06·(L−1))` capped at 5, `prefect` unchanged). Boss waves (`leader`/`boss`) use base counts; normal waves use `_horde_count`. Waves are queued in `pending_spawns` and flushed up to `MAX_ACTIVE_ENEMIES = 64` (refill 6 per 0.35 s as enemies fall); `enemies_alive()` includes queued counts and wave-clear waits for both. Clearing a wave heals the player 18% max HP (once per transition). Duplicate spawn positions scatter within 3.2 m of a spawn point. `campus_showdown` runs at `LAYOUT_SCALE = 1.4` (~80 × 59 m).
- **Weapon traits & statuses:** each weapon base's `trait` (from `data/items.json`) resolves via `data/weapon_traits.json` and appears as `stats.weapon_trait`; `Game.get_stats` applies `rally` (+15% attack speed) and `wide` (+20% arc), `heavy_knock` (+30% knock); `Player._hit_enemy` applies steady/precision/boss_bane damage modifiers, scholar XP (in `BattleController`), hype/rally multipliers, and on-hit statuses. `Enemy.apply_status` manages `bleed` (DoT every 0.5 s, bypasses guards), `slow` (speed ×(1−amt)) and `vuln` (+20% damage taken), with timers ticking in `_physics_process` and `move_speed()` applied to approach/strafe/charge-init movement.
- **Enemy scaling by territory level:** `hp × (1 + 0.20·(L−1) + 0.012·(L−1)²)`, `damage × (1 + 0.12·(L−1) + 0.007·(L−1)²)`, `xp × 0.5 × (1 + 0.12·(L−1))`, money ranges × `(1 + 0.05·(L−1))`.
- **Player scaling:** max HP `70 + 11.5·(L−1) + 7·grit`, damage multiplier `1 + 0.048·might + gear/bonus`; light combo `0.92 / 0.98 / 1.22`, heavy `1.9`, Hall Storm `0.82 × 3` pulses for 60 HYPE (minus special-cost gear), snack 35%.
- **Item roll:** rarity via weighted table tilted by luck/grade; base filtered by slot, tier ≤ grade cap and level requirement; damage scales `(1 + 0.155·(lv−1)) × rarity.mult`, armor/HP scale `(1 + 0.13–0.135·(lv−1))` damped by rarity; rarities add 0–4 weighted affixes. Flat/percent/flat-decimal affix types are supported. Power score (`GameData.item_power`) drives upgrade markers, sorting and the autopilot gear routine only; actual combat uses the stats.
- **Mystery Locker:** costs `40 + 8 × owned territories`, rolls at `max(player level, highest cleared territory) + 1` with at least Uncommon, grade cap = highest grade owned, +15% luck.
- **Save schema** (`version` 1): `profile {name, level, xp, attr_points, attrs, money}`, `inventory[]`, `equipment{slot:item_id}`, `owned[]`, `cleared{}`, `chronicle[]`, `flags{}`, `stats{kills,battles,victories,deaths,playtime,loot_found,damage_dealt}`, `playtime`. `load_game()` fills missing keys from defaults and normalizes numeric types; equipment pointing at missing items is cleared.

## Rendering & PS1 aesthetic (`assets/shaders/psx_surface.gdshader`)

- `render_mode unshaded, cull_back, depth_draw_opaque`. Unshaded means the look is fully authored, fast and stable across machines; no Godot lights are required in arenas.
- **Vertex:** world normal/depth, affine UV numerator (`UV × view depth`), and clip-space **vertex snapping** to a 180×135 grid (a softened PS1 GTE integer-precision wobble). `POSITION` is written directly.
- **Fragment:** `UV = mix(UV, uv_affine / depth, affine)` (the uniform is kept for optional A/B use but **defaults to 0.0 everywhere** — affine texture swimming on big tiled floors read as a bug during playtesting, so UVs are perspective-correct), texture × vertex colour × tint; light = ambient + sun × N·L × 0.58 (hand-rolled per-fragment using the vertex normal), optional emission; smoothstep fog from `fog_start` to `fog_end`; 4×4 Bayer dither to 28 levels. `flash` mixes to warm white for hit feedback.
- Defaults: affine 0.0 (off), snap_grid 180, quantization 28, interiors fog 15→44, outdoors 28→100+; sun/ambient/fog colours are per-layout via `Ctx.params`. The `window_pane` bucket adds emission for windows, light panels and sconces.
- **Weapon posing:** the weapon mount is a child of the character body, not the wrist. Every frame its position tracks the right hand (`wrist_r` in body space) while its quaternion aims the blade along an explicit body-space direction (forward/outward for idle, per-swing blends for light/heavy/special). This prevents wrist-chain rotations from pointing the weapon back at the character; it also inherits the body's death fall and special spin.
- **Models:** characters are built from Blender-exported part GLBs (head, torso, hips, upper/lower arm, hand, upper/lower leg, foot, with hair/accessories baked in) and assembled onto pivot nodes by `CharacterModel`. Locomotion, three light swings, heavy, special, spin, flinch and death are layered procedurally each frame, so hit frames always match gameplay timings. Characters have blob shadows (textured quads) instead of real-time shadows.
- **UI:** 640×360 canvas, bitmap-style Silkscreen for labels/numbers and Chakra Petch SemiBold/Bold for prose and headings, deep-navy panels with warm gold trim, no rounded corners, 1px borders and text shadows.

## Data-driven content

- `data/items.json`: `rarities[]`, `bases[]` (slot, name, model, tier, req, stats, flavor), `affixes{}`.
- `data/enemies.json`: `archetypes{}` and `leaders{}` (stats, model, scale, abilities, ability_cd, summon threshold/arch, volley arch, quote), `allies{}` (shared stats, name list, unused quotes).
- `data/territories.json`: `grades[]`, `factions{}`, `territories[]` with `layout`, `leader`, `connections`, `requires`, `reward`, `bonus`, `bonus_text`, `intel`, `map{x,y,r,label}`.
- `data/encounters.json`: per territory `{music,title,intro,waves[{banner,spawns[{arch,count}],leader?,boss?}]}`.

### Adding content without touching core code

- **New item base:** add to `items.json` `bases` (and optionally a weapon GLB in `assets/models/weapons/<model>.glb`); no code changes needed.
- **New enemy archetype:** add to `archetypes` in `enemies.json` with a `role` of `melee`, `bruiser`, `ranged` or `elite`; reference it from encounters. New leader: add to `leaders` and point a territory's `leader` at it.
- **New territory:** add to `territories.json` with map coords, connections, requires, reward, bonus, leader, layout; add an encounter entry with the same id. Bonus keys must be keys understood by `get_bonuses()`/`get_stats()`.
- **New tactical layout:** add a function in `arena_builder.gd` and a match case; set spawn points, player/ally spawns and bounds. Buildings/props are composed from `Ctx` buckets and GLB props.
- **New grade:** add to `grades[]` and tag territories with that grade id (sidebar/top bar/result chapter logic reads it generically; chapter intro triggers for any grade > 1 once its first territory is captured).
- **New prop or character kit:** extend `tools/blender_build_assets.py` lists and rebuild; `Assets` discovers parts by lower-cased node names.

## Testing strategy

- `tests/InspectGlb` / `tests/VisualTest` / `tests/WeaponTest`: asset and rendering smoke checks.
- `tests/ArenaTour.tscn`: builds every layout from a QA camera and saves `screenshots/arena_*.png`.
- `tests/FlowTest.tscn`: drives the real `Main` (inherits `Main.gd`) through new game → story card → autoplay Room 1A → result overlay → map after capture → save/load round-trip, with screenshots.
- `tests/UiFlowTest.tscn`: synthesizes a finished campaign, checks the ending report card is rebuilt with current stats, keep-playing → complete map, Mystery Locker popup/purchase at the scaled price, inventory open/close from the map, and title Continue round-trip.
- `tests/InputTest.tscn`: injects real Input actions/events without autopilot (mouse look, WASD, light/heavy/dash/special/heal, ESC pause, TAB inventory, a melee hit) and asserts state changes.
- `tests/HudShot.tscn` / `tests/CameraDebug.tscn`: live-battle HUD screenshot and camera/doorway diagnostics.
- `tests/FeatureTest.tscn`: injects a long-named legendary item + spares, checks long-name inventory layout screenshot, EQUIP BEST, SELL JUNK, TRAIN (+power and money), crew unlock/activation cap, gifting and active perk totals.
- `tests/BoundsTest.tscn`: walks the player into both Room 1A hallway seams (must stop), tests fall reset, and checks floor material affine=0.0 / snap_grid=180.
- `tests/CampaignTest.tscn`: drives all 12 territories in open order through the real Main + autopilot, auto-equips upgrades, spends attributes, buys Mystery Lockers, logs per-battle time, stall detection and failures, handles chapter cards and the ending, and saves `campaign_*.png`.
- Dev flags on the real game: `--dev-screen=title|strategy|intro|inventory`, `--dev-battle=<tid>`, `--dev-shot=<name>`, `--dev-delay=<sec>`, `--autoplay`.

## Balance & performance notes

- At 2× test speed the autopilot cleared the first 10 territories in 16–28 s real time each (32–56 s game time) before the first balance pass; that pass halved kill XP, steepened the level curve, cut territory rewards and made the reception counter in Administration non-colliding after a ranged enemy was found boxed inside it. A second pass (after the autopilot hit three straight defeats on Little Playground with only one ally) set the base ally count to 2 (cap 5), softened Little Playground's second/third waves and Captain Chad, eased the early XP curve and restored a little loot chance. Re-run `CampaignTest` for current numbers.
- AI decisions are throttled; separation is computed in the same 7–8 Hz tick. Characters use shared mesh resources and one shader material each; architecture is merged into per-texture buckets. Projectiles and FX are short-lived nodes freed by tweens. There is no object pooling yet; with 20–30 active enemies + FX the GL Compatibility renderer has ample headroom on the target GTX 1070 Ti.
- Test/debug `Engine.time_scale` is respected by hitstop (`_hitstop_restore`) so sped-up harnesses stay sped up.
