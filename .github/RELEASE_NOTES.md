## HALLS OF POWER — macOS build

Universal `.app` (Apple Silicon + Intel) for macOS 11 or newer, built automatically by GitHub Actions with Godot 4.8.

### What's new in v3.5.0 (weapon movesets/enders, 10 unique mid-boss mechanics, cutscene portraits, full axis remap)

- **Weapon classes now have distinct animations AND enders** (not just stat modifiers):
  - `CharacterModel.play_attack(style, duration, weapon_class)` layers a class-specific pose: **heavy** crouches wide with both hands and extra follow-through; **long** lunges the body forward on the swing; **fast** adds a compact twisting flurry; **thrown** winds the arm back then whips it forward with a step.
  - **Light combo ender (3rd hit):** HEAVY → **QUAKE SLAM** (second 360° ground ring, +55% hit, launch/stagger); LONG → **SWEEP LUNGE** (lunge 6.2 m/s + wider 205° follow-through arc); FAST → **FLURRY ENDER** (two extra blur hits); THROWN → **RICOCHET TOSS** (3 player-team bouncing balls jump to the nearest enemies).
  - **Heavy ender:** HEAVY → **SEISMIC SLAM** (late shockwave ring); LONG → **PIERCING LUNGE** (narrow 68° thrust, 1.85 m extra reach, lunge 8.2 m/s); FAST → **TWIN BLUR** (second 55% spin hit); THROWN → **BOMB TOSS** (arcing splash dodgeball instead of a swing).
  - `WeaponMovesetTest`: all 4 classes match animation class, light ender and heavy ender; thrown ender spawned +3 projectiles.
- **All 10 new mid-bosses got a truly unique mechanic** (`abilities[0]`, implemented in `enemy.gd`, wired in `data/enemies.json`, validator knows them):
  - Hall Sweep Captain — **Broom Sweep**: 6.2 m vacuum pull then 4.8 m spin knockback.
  - Substitute Bus Driver — **Double Charge**: two parallel bus lanes, then dashes through to the end.
  - Recess Warden — **Tether Yank**: pulls the player in from 11.5 m, slows, then slams if close.
  - Substitute Lunch Lady — **Mystery Meat**: 5 arcing splash meatballs scattered around the player.
  - Student Council Treasurer — **Budget Cuts**: drains 35 HYPE, embargoes snacks 5 s, slows and chips.
  - Detention Proctor — **Detention Ring**: 4 delayed cardinal blast circles.
  - Faculty Sentinel — **Checkpoint**: forward 6.2 m thrust + 4 s ward (55% damage reduction, "HALL PASS DENIED").
  - Night Custodian — **Floor Polish**: 3 widened 3 m wet-floor zones applying heavy slow.
  - Player Two — **Coin Barrage**: 3 waves of 3 bouncing projectiles in a fan.
  - HOA Inspector — **Citation Strike**: 3 tracking delayed blasts along the player's velocity.
  - `LeaderMechanicsTest`: `unique=10 executed=10`, one distinct mechanic per mid-boss.
- **Cutscene portrait art:** `CutscenePortrait` renders a framed **3D bust of the actual speaker model** in an own-world SubViewport, with a speaker-tinted retro backdrop (washed gradient, spotlight beams, floor band, scanlines, corner brackets, "PINECREST FIELD FILE" tag) and idle camera/model drift. Model lookup covers all 20 leader + companion speakers tested (`all_resolved=true`), including the new mid-bosses. Also fixed cutscenes being parented to `Main` (rendered behind the UI CanvasLayer) — now added to `ui_layer`; screenshots `screenshots/cutscene_portrait_hilda.png`, `cutscene_portrait_milo_page2.png`.
- **Full axis remapping in Settings:**
  - New `AXIS_ACTIONS`: MOVE X, MOVE Y, CAMERA X, CAMERA Y; each cycles through 12 bindings (axes 0–5, normal/inverted, shown `-LS X`, `RS Y`, `TRIG R`...), persisted under `"axes"` in `hop_settings.json`.
  - Player movement/camera read the remapped axes directly (`Settings.move_vector()`, `Settings.axis_value()`); default fixed joypad motion bindings were removed from `move_*` so remapping has real effect (verified `joy_motion_on_move=0`). Settings screen now has 21 navigable rows (9 left + 8 buttons + 4 axes), fits above footer; screenshot `screenshots/settings_axes.png`.
  - `AxisRemapTest`: cycle `LS X → -LS X → LS Y`, save/reload `-RS X` / `TRIG R`, UI rows 21.
- **QA:** scan + validator clean (26 leaders, all abilities known); new tests WeaponMoveset, LeaderMechanics, CutscenePortrait, AxisRemap green; Settings, ControllerNav, Weapon, Cutscene, Deck, Feature, CombatMechanics, Skirmish, CutscenePortrait green; `SixWaveSmokeTest` rm101/gym/arcade all 6/6 victories with mid-bosses (126 s / 88 s / 108 s game-time). Full 24-stage CampaignTest/EndgameSmoke still not re-run on the 6-wave data (unchanged open item).
- **Android:** versionCode 24 / version 3.5.0.
- **Still open:** full-campaign autoplay on 6-wave content, manual Steam Deck/RP6 verification, more unique mechanics for older leaders, additional story scenes using the new portraits.

### What's new in v3.4.0 (scope/scale pass: 6-wave levels + mid-bosses, ALL arenas enlarged)

- **Levels are no longer one-minute bursts — 22 non-war encounters rebuilt from 3 waves to 6:**
  - Authored structure: existing Wave 1 → existing Wave 2 → new **Wave 3 Midway Skirmish** → new **Wave 4 Mid-Boss** (+ escort) → new **Wave 5 Elite Escort** → existing Final Boss wave. Crafted waves use fixed (`no_horde`) counts so late-game levels don't explode; W1/W2/Final still grow with level.
  - **10 new named mid-bosses** in `data/enemies.json` (cloned kits, own stats/quotes): Hall Sweep Captain, Substitute Bus Driver, Recess Warden, Substitute Lunch Lady, Student Council Treasurer, Detention Proctor, Faculty Sentinel, Night Custodian, Player Two, HOA Inspector. Mid-bosses spawn at 58% HP / 78% attack scaling; 26 leaders total, validator clean.
  - Between-wave recovery raised 18% → **28%**; mid-boss and elite waves are smaller/survivable; ring counterattack squads capped at **2 per ring per wave** (reset each wave) so they can't spiral into endless adds.
  - `tests/SixWaveSmokeTest`: **true level-1 run with 86 HP and starter gear — victory in 309 s game-time (~5.2 min), 6/6 waves, Hall Sweep Captain mid-boss seen and cleared**; level-22 loadout Gym 6/6 victory; level-23 loadout Arcade 6/6 victory (mid-bosses Detention Proctor / Student Council Treasurer). All three previously ~1 min / 3 waves.
- **Every remaining old arena enlarged by hand (no uniform scale hack):**
  - **East Hallway** 37.8×16.2 → **64.8×27.0 m**: Assembly Sports Hall annex — full court, hoops, bleachers, assembly stage, windows.
  - **Little Playground** 41.6×35.2 → **64.0×51.2 m**: expanded fenced yard + east blacktop half-court, hoop, benches, trees.
  - **Art Room** 25.2×21.0 → **53.2×30.8 m**: sculpture studio — plinths, clay blocks, worktables, kiln, racks, windows.
  - **Computer Lab** 29.0×21.8 → **58.0×31.9 m**: esports arena + server hall — rows of stations, giant projection screen, server racks, lockers.
  - **Science Lab** 33.0×24.0 → **63.0×33.0 m**: greenhouse/chem annex — raised planting beds, chem benches, glass wall, fume hood, shelves.
  - **Administration** 29.0×23.2 → **58.0×31.9 m**: records hall + detention wing — filing stacks, long tables, benches, podium, portraits.
  - **The Big Yard** 54.4×41.6 → **67.2×54.4 m**: second practice court east + south court, hoops, bleachers, benches, trees.
  - Already large: Room 1A 47×33.5 (east study hall/loft/nook), Cafeteria 60×42, Gym 72×48, Library 64×44, Campus 110×80. All 13 layouts + campus top re-shot in ArenaTour at 59.9–60.3 fps.
  - Spawn points moved into clear aisles and the doubled Computer Lab station wall removed (it had sealed off the annex).
- **Fixes:** overlapping hitstop now preserves the prior base `Engine.time_scale` instead of snapping to 1.0 (affected accelerated QA runs); counter squads reset per wave.
- **QA:** scan + validator clean (`26 leaders`, all refs resolve); `ArenaTour` 14/14; `StageTest` expanded maps: east_hall 64.8×27.0 / little_yard 64×51.2 / art_room 53.2×30.8 / computer_lab 58×31.9 / science_lab 63×33 / admin 58×31.9 / big_yard 67.2×54.4, 59.9–60.3 fps; `SixWaveSmokeTest` all victories. `SkirmishTest`/`ControllerNavTest` green from v3.3.0.
- **Not yet re-run:** full 24-stage `CampaignTest`/`EndgameSmokeTest` on the new 6-wave data (the old 12/12 result predates this expansion); the three-stage six-wave smoke is the evidence so far.
- **Android:** versionCode 23 / version 3.4.0.
- **Still open:** distinct weapon animations/movesets, unique mechanics per new leader, cutscene portrait art, full axis remapping, and a fresh full-campaign autoplay run on 6-wave data.

### What's new in v3.3.0 (no enemy warping, real push-and-pull, controller menus, bigger Room 1A)

- **Enemies no longer warp around in normal play:** the old relocation leashes now run **only under autoplay** (for the headless QA bots). In human play enemies use new raycast fan steering (`_steer_clear` in `enemy.gd`): probe ahead, fan ±35°…±135° around desks/counters/wall corners while keeping speed, no teleport pops.
- **Push-and-pull now exists in every normal battle** (not just the finale):
  - Two overlapping relay rings **A/B** around the first push toward the arena centre (flags, coloured rings, HUD A/B pips in place of the meaningless kill-progress readout).
  - Capture meter is driven by who is actually standing in the ring: player 1.25/side + allies +0.25 each − enemies −0.30 each; crossed with hysteresis; unopposed enemy front drifts it back.
  - Enemy **counterattack squads** march on your captured rings every ~13–18 s; you get **+8% HP** on capture.
  - **Holding both rings = pushing the front:** `TERRITORY CONTROL` shows true spatial momentum, enemies take **+15%** damage, you regen **1.2%/s** and get push/hold callouts. If enemy momentum drops below −60%, they hit **+12%** harder and "THEY'RE PUSHING US BACK" fires.
  - `tests/SkirmishTest`: both rings captured from the midpoint, momentum 0.45→**0.83**, control 0.91, push-state heal active.
- **Controller navigation across the menus** (`tests/ControllerNavTest`):
  - **Title**: default focus on NEW CAMPAIGN; help modal focuses its button and closes on B.
  - **Settings**: full row navigation (D-pad select, left/right adjust, A toggle, B/esc back) with highlight; master 0.9→0.95 verified.
  - **Strategy map**: focus lands on sidebar; LB/RB or ←/→ cycle nodes (rm101→east_hall→little_yard verified); explicit focus chain Mod→Deploy→Gear→Crew→Locker→Title, D-pad down goes to GEAR; locked deploy/locker buttons stay focusable and show their reason.
  - **Inventory**: item/equip rows are focusable with gold focus frame and focus is restored after refresh (row moved); **Crew**: roster cards focusable/restored (milo→priscilla); **Pause**: RESUME focused, D-pad moves, B resumes; **Result/Ending/Medal Gallery**: primary button focused, B backs out.
- **Level 1 is no longer small:** `classroom_wing` rebuilt from **21 × 28.5 m (598 m²) → 47 × 33.5 m (~1,575 m², 2.6×)** by hand: opened the lobby east wall and hallway end into a new **East Wing** — study hall with tables/lockers/bookcases, a **1.35 m loft stage** with steps, a **0.9 m reading nook**, 4 high windows, raised rugs/zones, 16 ceiling panels, 14 new spawn points. `StageTest rm101` bounds `[P: (-10.5, -14.5), S: (47.0, 33.5)]`, 60.3 fps; ArenaTour cutaway re-shot.
- **QA:** scan + validator clean; `SkirmishTest`, `ControllerNavTest`, `CombatMechanicsTest`, `StageTest rm101`, `CafeteriaTest`, `ArenaTour` green. Full `CampaignTest`: **12/12 won, complete=true, 855 s, no stalls**, one retry after a defeat on Science Lab; auditorium war 53 s; level 17, owned 12/24.
- **Android:** versionCode 22 / version 3.3.0.
- **Still to do (honest):** only Room 1A got the map rebuild this pass — Art Room, Computer Lab, Science Lab, Admin, Hallway and the two yards are still small; weapon movesets/animations, unique new-leader mechanics, cutscene art and full axis remapping remain.

### What's new in v3.2.0 (all-route + NG+ autoplay pass, final ArenaTour gallery)

- **All three After School routes autoplay-tested end to end (`tests/EndgameSmokeTest`):**
  - **WATCH ROUTE** bus_loop → corner_store → rec_center → public_library → `cleared=true progress=[4,4] ok=true`
  - **MAIN STREET RUN** skate_park → laundromat → arcade → tunnel_walk → `cleared=true progress=[4,4] ok=true`
  - **HOME STRETCH** pizza_plaza → front_lawn → city_hall → block_party → `cleared=true progress=[4,4] ok=true`
  - 12/12 After School stages won (no defeats logged), player grew 20→30, `failures=0`; JSON in `screenshots/endgame_smoke.json`.
  - **NG+ smoke:** `Game.start_ng_plus()` → `cycle=1`, `normal_ranks_preserved=12 (before=12)`, first NG+ battle `rm101` enemy `battle_level=6` (+5), `won=true`, ownership reset to `["rm101"]`.
- **ArenaTour final gallery updated:** authored layouts (cafeteria, gym, library, campus_showdown) now use **ceiling cutaway overhead cameras** inside their bounds (previous cameras sat outside south walls and showed giant floor slabs). Re-shot all 13 layouts + campus top; overview sheet `screenshots/arena_final_rebuilt_sheet.png` reviewed: cafeteria zones/serving line/booth, gym court/bleachers/stage, library shelves/balconies/rugs, whole campus lanes all read clearly.
- **QA gates now green:** validator clean; scan clean; full `CampaignTest` 12/12 0 defeats complete; `EndgameSmokeTest` all routes + NG+ 0 failures; Flow/UiFlow/UiModal/Bounds/Deck/Cutscene/Voice/Heelys/Route/Replay/Settings/Music/CombatMechanics/War/WarFinish tests; `PlaythroughBot` 77-shot visual pass done.
- **Android:** versionCode 21 / version 3.2.0.
- **Still open:** manual Steam Deck re-verification (automated DeckTest green), RP6 frame-time measurement, and the deeper content gaps from the audit (distinct weapon animations/movesets, unique mechanics for the four new leaders, 9 non-rebuilt layouts, cutscene portrait art, full controller/axis remapping, loading/title art).

### What's new in v3.1.0 (cafeteria floor fix + bot-playthrough visual pass)

- **Cafeteria floor flash fixed:** the authored cafeteria's zone overlays were 4–6 mm above the base floor — z-fighting at distance with PS1 vertex snapping. Now depth-separated: base 0 cm, dining 2.6 cm, patio 3.0 cm, serving line 3.2 cm, checker accents as flat quads at 4.8 cm (no thin coplanar boxes); base floor switched from the harsh cyan checker texture to calm linoleum with soft grey tint. `GroundHeights` verifies cafeteria floor tops (`0.0480 m` / `0.0320 m`) stay under the 6.5 cm FX plane.
- **Bot playthrough + per-image QA:** new `tests/PlaythroughBot.tscn` plays the full campaign with autoplay, grabbing a screenshot every 10 s wall-clock (4× battle speed). Result: **12/12 battles, 0 defeats, `complete=true`, 77 screenshots (13 min)**, saved in `screenshots/playthrough/shot_001..077.png` with contact sheets and per-image ledger `IMPROVEMENTS.md`.
- **Improvements driven by the screenshots:**
  1. **Hit flash** no longer turns enemies into pure-white mannequins: shader mix reduced to 65% and tinted warm; actor flash 0.8 / 0.065 s.
  2. **Quick-feed** capped 5→4 lines to reduce left-HUD clutter.
  3. **Cafeteria floor** depth/calm base fix above.
  4. **War HUD** objective corrected to `TAKE 5 BASES — BREAK THE PRINCIPAL'S SHIELD` → `DEFEAT PRINCIPAL POWERS!` when HQ unlocks; removed duplicate/overlapping objective line.
  5. **Strategy map** decluttered: label font 8→7, status line only for selected/available nodes, route legend moved clear of the click hint.
  6. **Gym** bleachers recoloured warm wood (giant blue slabs in foreground gone).
  7. **Library** ambient lifted slightly + three reading rugs added to break up empty dark floor pools.
  8. **Campus** non-blocking lawn hedges + brick walk paths added for war shots.
  - Every one of the 77 images is mapped to at least one implemented improvement in `screenshots/playthrough/IMPROVEMENTS.md` (many share the systemic flash/feed fixes).
- **Validation:** scan clean; content validator clean; GroundHeights all_ok; CafeteriaTest clean; StageTest auditorium 60.1 fps; bot run clean.
- **Android:** versionCode 20 / version 3.1.0.

### What's new in v3.0.0 (war finale completion + reliability, ending cutscene, mix)

- **War finale can now actually finish:**
  - New **HQ unlock latch**: the first time you hold 5 bases at once, `hq_unlocked` latches on — Principal Powers' shield drops permanently, the map locks into final-showdown mode (no more base yo-yo), the HUD objective flips to `DEFEAT PRINCIPAL POWERS!`, and the autopilot/player can finish him.
  - **Balance pass:** enemy cap `min(110, 20 + 12×enemy bases + 5×live captains)`, allied cap `min(120, 42 + 15×player bases)`; slower enemy stream (2 every 0.30–0.38 s) vs faster allied stream (3 every 0.16–0.20 s); capture pressure now counts player strongly (`1.5 + allies×0.55 − enemies×0.55`) and recapture is deliberately slow (≤0.10/tick, pressure×0.03); captain death sets 0.55 starting capture + spawns 6 allied defenders; each captured base grants a **second wind** (+18% max HP) to the New Kid; enemy rally reduced 12→8.
  - **Autopilot war tactics:** if no live non-HQ captains remain (or HQ is unlocked), autoplay targets the live base captain, then Principal; all damage to the player in war mode scaled ×0.62 so the finale is survivable at base level 13 without gear.
  - `WarFinishTest` (level 13, no gear, auditorium): bases swing **1→2→3→4→5/6**, `hq_unlocked`, Principal down, **`state=won` at ~106 s**, enemies 0, kills 426; player finishes at 123 HP. (Previously: player died at 40–50 s with 1–2 bases.)
- **Campaign autoplay reliability (non-war):** enemy navigation leashes added — **distance-progress** (no closing progress for 3 s → relocate to a clear slot near target), **no-LOS close** (in attack range but blocked for 2.2 s → relocate), **stuck** (no movement progress for 2.5 s → relocate) and **ranged lost** (out of LOS >6.5 m for 5 s). Full campaign run on this tree reached 11/11 school victories with **0 stalls** before the finale (previous runs stalled indefinitely on a dodgeballer/hall monitor behind walls).
- **Ending cutscene hooked:** `_show_ending()` plays the JSON `ending` cutscene once per save (`Game.has_seen_cutscene("ending")`) before the ending card; tests/autoplay still proceed via the seen flag.
- **Mix pass:** SFX base −3 → −4.5 dB, music base −9 → −11 dB for voice headroom under the 76-clip library.
- **Android:** versionCode 19 / version 3.0.0.
- **QA — full campaign autoplay now completes:** `CampaignTest` end-to-end on this exact tree: **12/12 battles, 0 defeats, 1 transient stall detected (Cafeteria, resolved by the leash), 773 s real time, `complete=true`, level 16, owned 12/24**, ending flow reached; finale auditorium war won in **82 s**. `WarFinishTest` also wins (state=won at ~106 s, level 13 no gear). Validator/scan clean; Flow/UiFlow/UiModal/Bounds/Deck/Cutscene/Voice/Heelys/Route/Replay/Settings/Music/CombatMechanics/War tests green. Manual Steam Deck re-check and full all-route/NG+ autoplay still open.

### What's new in v2.9.0 (music variations for After School / NG+ / boss)

- **Three new looping music tracks** (procedural remixes of the generated score, 22.05 kHz PS1-crunchy mono):
  - `music_afterschool.wav` (32.3 s) — laid-back, echo-laden dusk battle groove (slower/pitched-down battle theme with low-end warmth).
  - `music_ngplus.wav` (24.3 s) — tighter, faster, brighter NG+ battle theme.
  - `music_boss_after.wav` (25.6 s) — heavier, grinding boss theme with driven low end for After School lane finals and NG+ bosses.
- **Automatic selection in battle:** normal battles in Grade 5+ (After School lanes) play `afterschool`; any NG+ battle plays `ngplus`; boss waves play `boss_after` for After School / NG+, else `boss`. Campaign map/title music unchanged.
- **Audio registry expanded** to 6 music streams; `MusicTest` confirms all six load with loop lengths and active switches (`tracks=[campaign:36.9s, battle:27.8s, boss:25.3s, afterschool:32.3s, ngplus:24.3s, boss_after:25.6s] missing=[]`).
- **Android:** versionCode 18 / version 2.9.0.
- **Still open:** SFX mix polish, Windows CI artifact, title/loading art pass, opening/ending cutscene hooks, full campaign + all-route + NG+ autoplay QA, manual RP6/Steam Deck final verification.

### What's new in v2.8.0 (Heelys rail physics + voice variety; includes v2.7.0 settings/save work)

- **Heelys re-thought as wheels on rails with steering agency** (no more "ice"):
  - Replaced the low-accel free-slide model with a **scalar speed along the wheel heading** (`along`) plus a **sideways-slip vector** that is actively killed (28 m/s² + slip-proportional grip) — velocity is pinned to the skates' forward line.
  - Steering turns the heading fast (13.5 rad/s) and the velocity carves after it; you keep speed through carve turns instead of drifting wide.
  - Push-off is snappy (24 m/s² below 4 m/s, 10 m/s² rolling), coasting still rolls (2.2 m/s² decay, ~3.5 s from top speed, tracks straight), and opposite input **brakes hard at 34 m/s²** then pushes back — no endless sliding.
  - `HeelysTest` (gym, non-autoplay) → `straight speed=7.98 align=1.0`, `carve speed=7.98 align=1.0 slip=0.0`, `coast s0=7.98 s0.6=6.66 slip=0.0`, `reverse 7.98` aligned. Cameras/jump/Heelys tackle unchanged.
- **Voice variety overhaul — no more one-line Milo loop:**
  - The root bug: `crew.json` cycled 3 different wave lines in the feed while always playing the single `milo_wave` clip ("crowd of nine"), so the line repeated regardless of text. Crew wave lines are now 4 per companion with **matching voice clips for every line** (`milo_wave`, `milo_wave_2..4`, same for Priscilla/Dex/Tank/Sunny/Wren), and the battle handler picks the clip matching the line it displays, with anti-repeat companion rotation and persistent line cycling across battles (`VoiceTest`: 24/24 wave clips present, cycle 1→2→3→0 confirmed, missing=[]).
  - **48 new native-voice clips** generated via `tools/gen_voice_variety.py` (total library 76 clips, none from the personal/Zizek voice): 24 aligned crew wave clips, 4 Principal loudspeaker announcements, 4 Milo play-by-play calls, and **16 boss phase-2 taunts** (`boss_<leader>_2`) triggered at 22% HP and on war captains' phase-2 enrage.
  - Wave chatter now alternates between **Principal PA announcements** (4 lines + voices) and crew barks based on wave/territory; Milo's play-by-play tick slowed to 11 s and cycles 4 lines **with voiced calls**, suppressed while another voice is speaking.
- **Also carries v2.7.0** (previously uncommitted): Settings screen (audio buses, screen shake/hitstop/camera scale, subtitles, pad remap column), 3 save slots + legacy migration + save-on-quit, `SettingsTest` evidence.
- **Android:** versionCode 17 / version 2.8.0.
- **Still open:** music variations + SFX mix polish, Windows CI artifact, title/loading art, opening/ending cutscene hooks, full campaign + all-route + NG+ autoplay QA, manual RP6/Deck final check.

### What's new in v2.7.0 (Settings screen, audio buses, controller remapping, save slots/migration)

- **Settings screen** (title → SETTINGS, `SettingsScreen`, persisted to `user://hop_settings.json`): Master / Music / SFX / Voice volume sliders (click left half − / right half +), Screen Shake scale, Hitstop scale, Camera Distance scale, Subtitles toggle, Save Slot selector (1–3 with SAVED/EMPTY), and a **full controller remap column** for Attack, Heavy, Storm, Jump, Dash, Snack, Interact, Heelys (click row cycles button; applied live to InputMap; falls back to A/X/Y/B/LB/RB/L3/RB defaults).
- **Audio buses:** `Settings` autoload creates Master / Music / SFX / Voice buses; `Audio` routes pooled SFX → SFX, music → Music, voice → Voice; buses are volume-controlled independently. Verified in `SettingsTest`: master=0.5 → −6.0 dB, Music −7.96 dB, SFX bus idx 2, Voice idx 3.
- **Gameplay hooks:** `BattleController.add_shake` scales by `Settings.shake_scale`; `request_hitstop` scales by `Settings.hitstop_scale`; player camera spring length multiplies by `Settings.camera_scale`; cutscene dialogue text respects `Settings.subtitles`.
- **Save system:** three independent slots (`user://save_slot1/2/3.json`) with per-slot rotating `.bak`; legacy `save_campaign.json` auto-migrates into slot 1 on first launch (original left as backup); slot selector in Settings; `SettingsTest` confirms slot 1 holds level 1 and slot 2 holds level 7 independently; robust save-on-window-close via Main `_notification(NOTIFICATION_WM_CLOSE_REQUEST)`.
- **Accessibility defaults:** subtitles ON, shake 100%, camera 100%, all pad actions remappable.
- **Tests/vision:** `SettingsTest` green (bus dB, pad remap jump→B→restored, slot isolation, screen render); `screenshots/ui_settings.png` reviewed (heading overlap fixed).
- **Android:** versionCode 16 / version 2.7.0.
- **Still open:** music variations for After School/NG+/bosses + SFX mix pass, Windows CI artifact, title/loading art polish, opening/ending cutscene hooks, full campaign + all-route + NG+ autoplay QA, manual RP6/Deck final verification.

### What's new in v2.6.0 (Route branching: three After School lanes)

- **Branching route structure after the Auditorium anchor:** the 12 After School territories are now three independent 4-stage lanes, all branching from Auditorium (3 choices open at once), rather than one linear chain:
  - **WATCH ROUTE** (amber): Bus Loop → Corner Store → Rec Center → **Public Library** (lane final: The Bookworm, authored Library arena).
  - **MAIN STREET RUN** (cyan): Skate Park → Laundromat → Arcade → **Tunnel Walk** (lane final: Officer Marge, Science Lab arena).
  - **HOME STRETCH** (violet): Pizza Plaza → Front Lawn → City Hall → **Block Party** (lane final: Principal Powers, authored 110×80 Campus war arena).
- **Data-driven lanes:** each territory carries `route_id / route_name / route_step / route_final`; `requires`/`connections` now chain within each lane and require Auditorium only for lane step 1. Taking a stage in one lane never unlocks another lane.
- **Map visuals:** lane connections are colour-coded (amber/cyan/violet) with intensity showing progress; a route mini-legend at the bottom of the map shows `WATCH x/4  MAIN x/4  HOME x/4` with visited lanes lit; territory sidebar shows `ROUTE: <name> • STEP n/4 • IN PROGRESS / LANE FINAL / LANE CLEARED`.
- **Route clear flow:** defeating a lane's final boss records a saved route-clear (`Game.state.routes`), logs `Route cleared: <lane>.` in the Permanent Record, and adds `LANE CLEARED: ...` to the result screen.
- **Tests:** `RouteTest` green — with Auditorium held, exactly `bus_loop, skate_park, pizza_plaza` open; owning Bus Loop opens Corner Store only (other lanes unchanged); lanes resolve distinct finals/bosses/arenas (Bookworm/Library, Marge/Science Lab, Principal/Campus); clearing WATCH sets watch=true, main=false, home=false and logs the clear. Validator/scan clean.
- **Android:** versionCode 15 / version 2.6.0.
- **Still open:** settings/remapping/save slots, music variations, Windows CI build, opening/ending cutscene hooks, full all-route NG+ autoplay QA and manual Deck re-verification.

### What's new in v2.5.0 (Medal Gallery, map badges/times, challenge modifiers, authored After School waves)

- **Medal UX complete:** map nodes now show a coloured rank medal badge (S gold, A blue, B green, C gray) for every territory you have ranked; territory sidebar shows `BEST RANK / BEST TIME`; best clear times are saved (`Game.state.times`).
- **Medal Gallery** (new `MedalGallery` screen, button on title): all 24 territories × best rank + best time, with footer counters `MEDALS / S-RANKS / CHALLENGE RECORDS / NG+ CYCLE`, rank legend and Back/Esc. Vision-checked layout (`screenshots/ui_medal_gallery.png`).
- **Challenge modifiers pipeline:** `Game.MODIFIERS` = none / no snacks / heelys only / swordless; cycle with the new `CHALLENGE` button in the strategy sidebar (persistent help text). Effects wired into battle:
  - **No Snacks:** snacks start at 0.
  - **Heelys Only:** Heelys locked on, jump buffering disabled.
  - **Swordless:** weapon damage ×0.55.
  - Challenge runs record their own best ranks (`gym@no_snacks`), leaving normal ranks/times intact; first normal S-rank still pays +$120, challenge S pays +$40.
- **Authored After School encounters:** all 11 non-war remix stages now have unique wave compositions and banners instead of copied school waves — Bus Loop (lobber + grappler mix), Corner Store (shield monitors + Pep Squad Captain), Rec Center (grappler/bully tryouts), Public Library (lobber volleys), Skate Park (dodgeballers), Laundromat (shield walls), Arcade (dodgeball swarm + cheer), Tunnel Walk (grappler ambush), Pizza Plaza (lobbers + cheer), Front Lawn (shield/grappler), City Hall (prefects + shields). Boss waves keep each new leader.
- **NG+ record separation:** first NG+ stashes `normal_ranks` / `normal_times` before starting the new cycle, runs use separate `ranks`/`times`, so normal records are never corrupted; gallery shows current cycle + NG+ count.
- **Also:** result line now shows `RANK / BEST / TIME / DAMAGE / CHALLENGE`; strategy challenge button has its own overlays.
- **Tests:** `ReplayTest` green (`normal=S challenge=A time=95.5`, modifier cycle none→no_snacks→heelys_only→swordless, battle `no_snacks` → snacks 0, gallery render); validator clean; scan clean.
- **Android:** versionCode 14 / version 2.5.0.
- **Still open:** route branching lanes, settings/remapping/save slots, music variations, Windows CI build, opening/ending cutscene hooks, full all-route NG+ autoplay QA + manual Deck re-verification.

### What's new in v2.4.1 (native character voices, complete cutscene cast, punch-up extras)

- **All 34 character/boss voice clips regenerated with Breeze native/designed voices** (Asher, Reeve, Deema, Alma, Neo, Jamie) — no personal/Zizek clone anywhere in the repo. Each speaker gets distinct pitch + FX (PA principal, manic Milo, crisp Priscilla, deadpan Dex, huge slow Tank, dreamy Sunny, camcorder Wren, sharp Marge, whispering Bookworm, warm Hilda, robotic Admin Admin, plus new Watch Captain/Food Truck Baron/Arcade Champ/HOA President and all 12 leaders' boss intros). `tools/gen_character_voices.py` is the repeatable pipeline; manifest marks every clip `native: true`.
- **Cutscene cast complete:** added boss scenes for the four new After School leaders; every `voice` reference in `data/cutscenes.json` now resolves (`CutsceneTest: missing_voices=[]`, pages/advance/close verified). New cutscene lines include the Food Truck Baron's secret menu, Arcade Champ's 400k tickets, HOA citation and Watch Captain curfew.
- **Punch-up extras implemented in-battle:** Late-Pass Leo arrives late at 18 s; Quiet Samantha `"..."` after 5 KOs; Riley Recorder shushes the boss fight; Timmy Two-Lunches heal-eats +12 HP when you drop below half health. Encounter `intro` text now surfaces as a `FIELD NOTE` quick-feed at battle start.
- **Android:** versionCode 13 / version 2.4.1.
- **Still open:** opening scene/ending cutscene hooks (data exists; opening still uses the old 3-page modal and ending plays the ending screen), Medal Gallery + map-node badges, branching route lanes, challenge doors/modifiers, settings/remapping/save slots, music variations, Windows CI, full all-route NG+ QA.

### What's new in v2.4.0 (combat/enemy depth, war 2.0 systems, authored Library & Campus, cutscenes, NG+ foundation)

- **3 new enemy archetypes with distinct answers:**
  - **Shield Hall Monitor** (elite guard) — frontal light hits chip; heavy/air slam/special breaks guard, flanking works.
  - **Substitute Lobber** — high-arc lunch tray with 2.6 m splash + landing ring + lingering danger zone; keep moving or perfect-dodge.
  - **Hallway Enforcer** — counters 3 straight light hits with a `GOTCHA!` grab (0.85 s stun); heavy hits reset its counter, and it has a 4 s cooldown. Added to 16 encounters including Gym/Library/Science/Tech/Big Yard/Admin and all After School stages.
- **Boss mechanics completed:** Admin Admin now alternates **input swap + 4.2 s shield** (`PERMISSION DENIED`, 18% damage while up) and Administration enforces a **single-attacker queue** with `NOW SERVING #n: <offense>`; Bookworm whisper muffles heavy attacks to 60% (`SHHH`); Hilda fires a telegraphed 6.8 s **ladle shockwave** that must be jumped; Principal already reads your Permanent Record.
- **Weapon classes + 3 traits:** heavy / long-reach / fast / thrown classes now have distinct light/heavy enders (knock, reach, speed, mult bonuses); new traits **WHIRL** (Heavy fires a second 360° spin), **POGO** (air hits bounce you up + refresh a jump), **COUNTER** (Perfect Dodge releases a guard-breaking shockwave); added Janitor's Mop, Bouncy Ruler and Counter Stapler bases. Perfect dodge cooldown 0.95 s, +45% next hit, resets mash chain; stale combo at 4 lights (72%, no stun); heavy after 2 lights +25%.
- **Push & pull war systems hardened:** enemy columns target the **weakest held player base**; **rally wave** when the player holds 4+ bases (`ENEMY RALLY — HOLD THE LINE!`); **2-phase captains** at 50% HP (enrage + summon 3); **capturable lane gates** (`SHORTCUT OPEN`) on the Campus finale; **contested-base pressure rings** that grow/pulse with capture progress; HUD second pass with frontline arrow (`>>`/`<<`), **base ownership pips + captain HP ticks**, named frontline and explicit `OBJECTIVE: TAKE 5 BASES, THEN DEFEAT PRINCIPAL POWERS`.
- **Authored stages (no multiplier):**
  - **Library 64 × 44 m** — sunken reading pit, open book-stack rows, west study carrels, east reference desk, two balcony routes (north catwalk 2.8 m via stepped study boxes; south bridge 2.4 m), three 5.6 m wall-jump ladder shafts, 60 fps test.
  - **Campus finale 110 × 80 m** — three-lane outdoor war map: central avenue + plaza, north lane to Auditorium HQ, south lane to Front Gate/Cafeteria, east Gym, west West Hall; lane-divider buildings with centre gates that open on captures; `StageTest` at auditorium: bounds 110×80, 60.2 fps, 6 bases, 2 gates, momentum active.
  - **After School twists** on all 12 remix stages: night lighting, extra climbing platforms, or barricade doors (applied per territory `twist`).
- **Story foundation:** new JSON-driven `CutsceneScreen` (PS1 still, speaker portrait, subtitles, voice, Enter/Space/A/click next, Esc skip) with data/cutscenes.json: chapter 2–5 scenes, Bookworm/Hilda/Admin Admin/Principal boss intros, ending payoff; auto-plays once per save before non-autoplay battles, skipped in autoplay/tests. **New After School leaders**: Neighborhood Watch Captain, Food Truck Baron, Arcade Champ, HOA President assigned across the remix chapter.
- **Replay foundation:** best rank now shown in the territory sidebar (`BEST RANK: S`), first S-rank awards +$120; **NG+**: title-screen `NEW GAME+` button once campaign is complete — carries gear/crew/stats, resets ownership/ranks, +5 enemy levels per cycle.
- **Hardening:** rotating `.bak` save backup on every write.
- **Android:** versionCode 12 / version 2.4.0, stable signing key + GitHub auto-update.
- **Still open (next pass):** new recorded voice clips for the 4 new leaders + extra cutscene lines; full Medal Gallery + map-node rank badges; branching route lanes; challenge doors/rematch modifiers; settings/remapping/save slots; extra crew literal gags; Windows CI build; full autoplay NG+ all-route QA.

### What's new in v2.3.0 (stage ranks/medals + hand-rebuilt Cafeteria)

- **Stage ranks S/A/B/C:** every victory now evaluates speed + damage taken (war battles time-weighted ×2.6): S = ≤15% HP lost in ≤75 s (land battles), A = ≤35% in ≤130 s, B = ≤70%, else C. The result screen shows `RANK S // BEST S // DAMAGE TAKEN n` with a NEW! flag on improvement; best rank per territory is saved in the profile (`ranks`) and logged in the Permanent Record. Gives every stage — including the 24-stage remix chapter — a StarFox-style medal chase and reason to rematch.
- **Hand-rebuilt Cafeteria (second authored stage, no multiplier):** 60 × 42 m open dining hall replacing the scaled room:
  - 42 m serving line with 1.05 m solid counter, trays, sneeze guard, 8 menu boards;
  - 16 cafeteria tables in four rows with wide aisles, checker floor;
  - west **3-tier bleacher booth** (climbable steps) and **stacked milk-crate platform route** in the middle-west;
  - east **patio** with planters, benches, vending court, water fountain;
  - two 5.4 m wall-jump pillars at the south corners, bins/flags, high windows and lights;
  - open plan with no blocking partitions; `CafeteriaTest` confirms 60×42 bounds, spawn/movement, no script errors; `cafeteria_new_battle.png` shows the hall in play.
- **Android:** versionCode 11 / version 2.3.0, stable signing key + GitHub auto-update.
- **Next toward $12.99:** Library and Campus finale rebuilds, map-side rank display/medal gallery, branching routes and NG+.

### What's new in v2.2.0 (weightier combat & movement, real colored character ragdolls, anti-mash depth)

- **Ragdolls fixed properly:** they were white and gappy because they reused the dying model's flash material and ad-hoc offsets. Ragdolls now use a clean duplicate of the character's own fabric material with `flash` reset to 0, the **exact CharacterModel pivot chain** (torso at 1.01 m, head +0.55, shoulders ±0.232/+0.455, hip joints ±0.105/0.89, arms/legs/feet at −0.275/−0.537 and −0.42/−0.82) and `Assets.make_mesh_instance` for every kit mesh. The kid you knocked out is the colored kid that tumbles — blue shirt/orange stripe and all — in 6 rigid pieces linked by 5 ConeTwist joints.
- **Weightier movement:** gravity 24→30, jump 10.4 (Heelys 10.8), double jump 8.8, wall jump 9.6; ground acceleration 30 (44 when braking to a stop), air control cut to 16; Heelys unchanged on its own curve. Landings now kick dust burst + ring + thud + camera punch scaled by fall speed.
- **Weightier combat:** finisher hitstop 0.035 s + extra shake, heavy hitstop 0.065→0.09 s + bigger shake, air slam 0.1 s hitstop + 0.42 shake, special pulses get hitstop/shake. Heavy after two or more lights gains +20%.
- **Skills & timing now matter — less mashing:**
  - **Perfect Dodge:** dashing while an enemy is in a windup/charge/ability within 5.2 m or an enemy projectile is within 4.2 m triggers `PERFECT DODGE`: +14 HYPE, ring, and the next hit deals **+45%** (consumed on hit). 1.1 s cooldown.
  - **Stale combo dampening:** 4+ consecutive light swings within 2.2 s drop to 72% damage and lose hit-stun, with a `STALE COMBO — mix in heavy / air slam / special!` prompt. Heavy, air slam and special reset the chain, so heavy/slam cancel into a light string is the intended loop instead of tap-tap-tap.
  - Special (Hall Storm) pulses reset the mash counter and now carry real impact feedback.
- **Also carries v2.1.0:** hand-rebuilt 72×48 Gym, base-fed war armies + frontline momentum HUD, panic on base capture.
- **Android:** versionCode 10 / version 2.2.0, stable signing key + GitHub auto-update.

### What's new in v2.1.0 (real character ragdolls, meaningful push & pull, rebuilt Gym)

- **Actual ragdolls, not bricks:** death now spawns a jointed ragdoll made from the character's own kit meshes — torso, head, both arms, both legs (6 rigid bodies + 5 ConeTwist joints), using the real character material. Limbs flop, collide with the floor/furniture and tumble for 3.6–4.6 s (active cap 5 big / 7 small). `RagdollTest` reports 11 nodes for a regular enemy and the screenshot shows the kid's body tumbling by the lockers. Crowd units use their own kit too.
- **Heelys tilted back:** the rolling stance now leans slightly back (torso −0.12, hips −0.06, chin up) instead of nose-down, with the wheels/scissor stance intact.
- **Push and pull that actually pushes and pulls (whole-school war):**
  - **Bases feed armies:** enemy soldier cap = 45 + 20 × enemy bases + 8 × live enemy captains (max 185); allied cap = 18 + 13 × player bases (max 105). Taking a base literally grows your crowd and shrinks theirs; killing a captain weakens their cap before you even flip his base.
  - **Momentum & front line:** capture swings momentum ±0.32 around the base balance; capturing a base breaks the nearby enemy line (22% panic damage + knockback to enemy crowd in the ring), while losing one calls for holding the line. HUD bar is now **FRONTLINE MOMENTUM**, and the line beneath names the **most contested base** (`FRONT: CAFETERIA  BASES 2/6  ARMY …`), so you can see where the fight is actually happening.
  - Spawn cadence scales with base count too (3+ bases = faster reinforcement streams).
- **Hand-rebuilt Gym (first proper stage, not a multiplier):** `_gym` is now authored directly at 72 × 48 m (2× old area, no global scaling) with distinct purposeful zones and vertical routes:
  - championship court with painted keys/centre, two hoops and wall pads;
  - west auxiliary mat room with stacked wrestling-mat platforms and two 5.6 m wall-jump pillars;
  - south locker corridor with lockers, benches, vending/fountain;
  - east assembly stage with steps, podium and curtain wall;
  - **4-tier bleachers** climbable step-by-step (0.5→2.0 m) leading to a **3.4 m north catwalk** for double-jump/mantle routes;
  - open-plan low divider stubs (no full walls blocking AI or sightlines); `GymTest` confirms 72×48 bounds, clean spawn/movement, no errors; `arena_gym.png` and `gym_new_battle.png` show the court, bleachers and stage in play.
- **Android:** versionCode 9 / version 2.1.0, stable signing key + GitHub auto-update.
- **Next:** roll the Gym pattern out one stage at a time (cafeteria, library, campus), then branching routes/medals to push toward a full-size paid release.

### What's fixed in v2.0.1 (reverted the 5× stage stretch)

The v2.0.0 "make every stage 5× larger" pass was a cop-out: multiplying each layout's footprint left huge empty rooms, distorted proportions, longer walks without content, and copy-pasted parkour towers — it damaged the feel of the game. This release **reverts the scale hack**:

- Restored v1.9.0 hand-tuned arena sizes and uniform scales (1.0–1.8; campus 1.8), human-scale walls and furniture, camera near 0.24 / far 190, original fog, original war crowd speed and base radii. Removed the procedural parkour tower/pillar layer and its Hall Pass tokens. Furniture collision, jumping, wall-jump, mantle, air dash, ground slam and Heelys all remain from v1.9.0.
- The After School chapter stays as an optional **remix chapter** of the 12 school arenas with higher-level encounters (24 territories total), now on the original tuned layouts instead of stretched ones.
- Real "bigger stages" will be hand-authored layouts with purposeful routes and density, one at a time — not a global multiplier. v2.0.0's scale changes were the wrong way to get there.

### What's new in v2.0.0 (REVERTED IN v2.0.1: 5× stages, parkour redesign, After School campaign — 24 territories)

- **Every stage is 5× larger in area (at least):** layout scales are now `sqrt(5) ≈ 2.24×` their previous linear size (e.g. gym 1.75→3.91, campus_showdown 1.8→4.02). Scaling is applied **horizontally only** — walls stay human-scale and furniture stays normal-sized instead of turning into giant toys. Camera/fog extended (far 330, near 0.30) to read the bigger maps.
- **Redesigned for the new movement kit:** every one of the 13 layouts now generates a deterministic **parkour layer** on top of its floor plan — four stepped towers (0.9 m → 1.85 m → 2.8 m, climbable with jump/double-jump/auto-mantle), two 5–6 m **wall-jump pillars**, and one glowing **Hall Pass token** on the top platform of each tower (`+18 HYPE`, `+$6`, collected by standing on it). Room 1A's static collider count rose 75 → 89, all with normal-sized props on a ~5× floor plan.
- **New Chapter 5 — THE NEIGHBORHOOD (After School):** 12 new territories (levels 13–24) after the Auditorium, bringing the campaign to **24 territories / 5 chapters**:
  - Bus Loop, Corner Store, Rec Center, Public Library, Skate Park, Laundromat, Arcade, Tunnel Walk, Pizza Plaza, Front Lawn, City Hall Steps, and the **Block Party** — a second whole-school war finale on an even bigger campus map with bases, captains and crowds.
  - New descriptions/intel, chapter modal, map nodes, faction/leader rotation and copied+retuned encounters; each new stage inherits its layout's 5× parkour redesign.
- **War-mode retuning for the huge maps:** crowd soldier speed 4.6–6.0, base capture radius up to 16 m so 200+ units can still contest rings across the enlarged campus.
- **Also carries v1.9.0:** Heelys rolling stance/wheels/carve/brake/tackle, humanoid 5–7-piece ragdolls, projectile spread + smaller hitbox, air ground-slam, Pep Squad Captain support archetype, Slammer trait + Deep-Dish Lunch Tray, crew banter, 7 voiced boss intros, A-jump/RT-attack controller map.
- **Android:** versionCode 7 / version 2.0.0, same signing key + GitHub auto-update.
- **Next scope work:** branching routes / mission medals, NG+, and more bespoke stage geometry per chapter; this release locks the 5× scale + 24-stage foundation.

### What's new in v1.9.0 (Heelys animation + feel, real humanoid ragdolls, dodgeable shots, new depth, remapped pad)

- **Heelys are now actually rollerblading, not ice:**
  - The New Kid has a **distinct Heelys riding stance** — crouched forward lean, scissored feet, arms out for balance, subtle wobble — plus **glowing cyan wheels** under both shoes that spin with speed. No more run cycle while rolling.
  - **Feel:** quick push-off (21 m/s² accel, faster reverse carve at 34), 1.46× top speed, normal turning, and real braking (9.5 decel — stopped from 8.2 m/s to 2.35 in 0.6 s instead of gliding forever). Jumping while rolling gets a slightly higher pop.
  - **Heelys dash = tackle:** dashing while Heelys are on damages and staggers every enemy you hit through (once per dash). `MovementTest` snapshot verified the stance; heelys speed 8.21, glide 2.35.
- **Real humanoid ragdolls:** deaths now launch a 5–7-piece articulated-looking ragdoll (head sphere, torso, legs, arm(s), weapon for captains/bruisers) with rigid-body physics, spin, bounce, 3–4 s life and auto-cleanup; `RagdollTest` reports 5 pieces for a regular and screenshots confirm chunks visible tumbling. Old 2-cube debris retired.
- **Enemy projectiles are no longer 100% hits:** aim now has distance-scaled lateral/vertical spread (0.35–1.3 m), randomized lead, volley balls get ±2.8° jitter and scatter; hit radius cut from 0.55 to 0.34 — sidestep, jump, or dash through dodgeballs.
- **Gameplay depth:**
  - **Ground slam:** press Heavy (RMB / X) while airborne to drop fast and smash a 3.2 m AoE with stun + knockback, ring/burst/shake and +12 HYPE.
  - **Slammer weapon trait** (+35% heavy/air-slam damage, +0.7 m slam radius) and new weapon base **Deep-Dish Lunch Tray** (lunch_tray model, tier 3) using it.
  - **New enemy archetype: Pep Squad Captain** (`cheer_captain`) — support cheerleader who pulses a 5.6 m `HYPE UP!` heal (+12% HP to nearby enemies) every 7 s; added to Gym, Cafeteria, Big Yard and Auditorium waves.
  - **Crew banter** between waves (Priscilla/Dex "Kevins", Milo/Priscilla crowd of nine, Tank/Dex binder forgiveness, Wren/vent, Sunny/Tank card).
  - **Voiced boss intros:** 7 new non-Zizek Breeze clips play over boss banners — Marge, Hilda, Bookworm, Admin Admin, Chad, Coach Brenda and Principal Powers ("Let's discuss your PERMANENT RECORD").
- **Controller remap (as requested):** **A = jump**, **RT = basic/light attack**, X heavy, Y Hall Storm, B dash, **LT = sprint**, **L3 = Heelys**, LB snack, RB interact, Start pause, Back gear; left stick move, right stick camera; D-pad/left stick + A/B in menus. Keyboard unchanged: Space jump, Shift sprint, C dash, V Heelys, LMB/RMB attack, Q Storm, R snack, E interact, Tab gear. HUD/title/README updated; `DeckTest` verifies all new bindings.
- **Android:** versionCode 6 / version 1.9.0, same signing key and GitHub auto-update.

### What's fixed in v1.8.2 (HUD control hint)

- Bottom-of-screen battle hint now matches the new movement kit: `SPACE JUMP · SHIFT SPRINT · C DASH · V HEELYS · LMB/RMB ATTACK · Q STORM · R SNACK · E PICKUP · TAB GEAR`.

### What's fixed in v1.8.1 (story dialogue dismissal, cutscene pages, remaining gags)

- **Story dialogue no longer stays up:** tapping **STEP INTO ROOM 1A** or **NOT YET — SHOW ME THE MAP** now always dismisses the modal — buttons grab keyboard/gamepad focus automatically, modal is hidden/removed immediately, and `Main` now force-closes any strategy modal whenever overlays close, changing screens, or entering campaign. Added `UiModalTest` covering both paths end-to-end.
- **Opening is now a 3-page cutscene sequence** (still PS1 text/voice, no FMV): Page 1 = Principal Powers' verdict on the loudspeaker (voiced), Page 2 = The New Kid, Page 3 = The Plan (with controls reminder) and the go/map buttons. Back/Next/Skip on every page.
- **Admin Admin — "YOUR SETTINGS HAVE BEEN UPDATED":** once his fight is underway, every ~11 seconds he swaps the player's light and heavy attacks for 5 seconds.
- **Administration PA:** "PLEASE TAKE A NUMBER. NOW SERVING 12." appears in Administration fights.
- **Literal extras actually appear:** full five-person crew squads now get one extra walk-on slot. Extras are shuffled and literal — Quiet Samantha ("...", +35% damage), Timmy Two-Lunches (+35% HP), Riley Recorder (stuns nearby regular enemies for 1.6 s with a quip), Backpack Doug (+18% HP), Late-Pass Leo (+25% damage, -15% HP), plus Hallway Gus, Fidgety Fiona, Milk Money Mike, Sticker-Pack Steph, Cafeteria Carl.
- **Android:** versionCode 4, auto-update pipeline unchanged; installs over v1.8.0 with the same committed signing key.
- **Still open:** Bookworm whisper already shipped; remaining todo is new enemy archetypes/traits beyond crowd + captains, and deeper multi-character/voice cutscenes.

### What's new in v1.8.0 (Atlyss/Pseudoregalia movement, solid furniture, Heelys, non-Zizek voices)

- **Platforming movement kit:**
  - **Jump** — Space / gamepad **RT** (right trigger), with coyote time and jump buffering.
  - **Double jump** — one air jump (blue ring + confirm blip).
  - **Wall jump** — kick off walls, lockers, bookshelves and other vertical faces; resets air jump and air dash.
  - **Ledge mantle** — jump toward a desk/table/bleacher/locker top within reach and the New Kid auto-pulls up and vaults onto it.
  - **Air dash** — one dash in mid-air per airtime (resets on landing or wall jump).
  - **Sprint** — hold Shift / gamepad **LT** on the ground for 1.34× speed.
  - **Heelys toggle on L3 (or V on keyboard)** — low-friction rolling: 1.5× top speed, lazy acceleration, long glide when you let go; popup confirms HEELYS ON/OFF.
  - Air control and knockback still work while airborne; lower camera/attack systems unchanged.
- **Solid furniture (no more clipping through desks):** every solid prop now gets a static collision footprint + height scaled/rotated with it — desks, teacher desks, cafeteria tables, benches, lockers, bookshelves, trophy cases, vending machines, computer stations, easels, bleachers, planters, trash cans, water fountains, hoops, podiums, trees, swing frames, bike racks, filing cabinets and flags. Wall-mounted boards/clocks/doors/curtains are skipped. That adds **~75 static colliders** in Room 1A alone and turns furniture tops into real platforming surfaces.
- **Voices regenerated without the Zizek clone:** all 10 clips now use other Breeze voices (Principal = Jamie Calder through the PA filter, Milo = Deema, Priscilla = Alma, Dex = Jamie Calder, Tank = Neo, Sunny = Reeve, Wren = White-Ra radio band, Marge = Deema sharp) with the same goofy character effects; old clone audio removed. Credits: ~10 short clips.
- **Android:** versionCode 3 / version 1.8.0, same committed debug signing key, auto-update from GitHub Releases continues to work; updates install over v1.7.0.
- **Testing:** `MovementTest` reports jump apex 1.71 m, double jump rising past 1.98 m, clean landing, Heelys 6.5 m/s with glide, 75 colliders in Room 1A; headless parse/validator clean.

### What's new in v1.7.0 (sidekick signatures, permanent record, boss gags, Android auto-update)

- **Sidekick signature moves in fights** (visible mechanics, not just barks):
  - **Dex — the binder:** every wave he marks one regular enemy as Page 41 (`PAGE 41: GUILTY` ring + popup); the marked kid takes **+30% damage** from the whole squad and Dex calls the cross-out when they drop.
  - **Priscilla — paperwork:** one enemy per wave stops for **3 seconds** filling in Form 12-B (`FORM 12-B: SIGN HERE`) while she explains that she filed the coup.
  - **Sunny — mustaches:** one enemy per wave gets a mustache and takes **+25% damage** (crit stand-in) — "There. Now he has a past."
  - **Wren — movie day:** once per battle (wave 2+) the TV cart rolls in and every regular enemy sits cross-legged, **stunned 2.5 s**, with a banner and voiced line.
  - **Tank — the apology:** after each wave, Tank tucks everyone in — **+10% HP to the squad** — and apologizes.
  - **Milo — play-by-play:** his commentary fills your **HYPE bar over time** and he calls kills every 8 seconds.
- **Permanent Record screen:** the Gear overlay now has a **RECORD** button showing up to 20 recent entries in an office-styled scrollable Permanent Record ("Nothing on file yet. Suspicious.").
- **Principal Powers reads your permanent record out loud mid-fight:** every ~11 seconds during his battle he quotes a real saved chronicle line ("Your permanent record says: …").
- **The Bookworm's library gag:** while he's alive in the library, the entire Master audio bus drops to a **-14 dB whisper**, restoring on victory/exit.
- **Lunch Lady Hilda:** Tank reacts to the plunger ("Ma'am, that is not a ladle.") when she appears with Tank on the squad.
- **Android auto-update from GitHub Releases:**
  - New `Updater` autoload checks `api.github.com/repos/hyperjank/halls-of-power/releases/latest` on launch, compares semver to `config/version`, and on Android picks `HALLS_OF_POWER_rp6.apk` or `HALLS_OF_POWER_rg477m.apk` by device model.
  - When a newer release exists, Android **automatically opens the direct APK download once per new version** (system installer asks for the final tap — Android does not allow silent install), and the title screen shows an **UPDATE vX — TAP TO GET IT** button on all platforms. Ignore state is kept in `user://updater.cfg`.
  - **Stable signing key committed** (`tools/android-debug.keystore`): CI and local builds now use the same debug keystore so new APKs install **over** the previous version; `version/code` bumped to 2 and `permissions/internet=true` added to both Android presets.
  - Android package name/version code remain `rp6` / `rg477m`; first manual install of v1.7.0 is needed because v1.6.0 predates the updater.
- **Still to come:** Admin Admin's input-swap and Administration queue gags, literal gimmicks for the ten extra crew, multi-scene cutscene player, and extra enemy archetypes.

### What's new in v1.6.0 (whole-school war scale, voiced school, crowd ragdolls, RN handhelds)

- **Whole-school war mode (Auditorium finale):** the last battle is now a 0.9×-scale push-and-pull war, not a 3-wave room:
  - Campus battlefield enlarged to **~103 × 76 m** (campus_showdown 1.8×) with **six capturable bases**: Front Gate (home), Courtyard, West Hall, Old Gym, Cafeteria, Auditorium HQ.
  - **~235 simultaneous units** — 165 enemy crowd soldiers + 70 allied student soldiers + named captains, crew and Principal Powers — on a single-mesh crowd kit (~1 draw call per soldier), released as continuous base-fed squads. Smoke test held **60 fps at 165+ active enemies / 296 kills in ~16 s** on the test box.
  - **Push and pull:** bases flip when their captain is down and you/allied crowd hold the ring; enemy squads march on your bases and flip them back; Captain Down banners, base rings/labels turn blue/red, school control bar counts bases, and **Principal Powers is shielded until five bases are held**.
  - HUD now shows `SCHOOL CONTROL`, `BASES x/6`, `ARMY` and updated objective text in war mode.
- **Combat variety + ragdolls:** enemy deaths (regulars, captains, principal) and war crowd deaths now spawn lightweight rigid-body ragdoll chunks (colored torso/head/limbs with bounce, spin, gravity, auto-cleanup and an active cap so 200-unit battles don't drown in debris) — full 5-piece goon topples for captains/bruisers, 2-piece for crowd soldiers.
- **Goofy voices — real Breeze TTS clips shipped:** 10 voiced 22 kHz mono WAV clips (Principal Powers on a nasal PA filter, Milo fast/high, Priscilla crisp, Dex low, Tank very low/slow, Sunny dreamy, Wren radio-voiced, Marge sharp) in `assets/audio/voice/`, wired through `Audio.voice()`:
  - Principal's announcements are voiced on Room 1A, Computer Lab and Auditorium.
  - Crew wave barks play their voiced lines (one per wave, rotating).
  - The opening story intro modal now includes Principal's first loudspeaker line with voice.
- **Crowd kits in the asset pipeline:** `tools/blender_build_assets.py` now builds `crowd_hall_monitor/bully/dodgeballer/prefect/ally.glb` single-mesh soldiers (rest-pose merged geometry + baton) alongside the 16 rigged character kits; validator now counts 21 character kits and still passes.
- **Android handheld builds: Retroid Pocket 6 and Anbernic RG477M** (new export presets, arm64-v8a, landscape, GL Compatibility, debug-signed sideloadable APK, minSdk 24, targetSdk 36):
  - `build/android/HALLS_OF_POWER_rp6.apk` (~30 MB, package `io.github.hyperjank.hallsofpower.rp6`)
  - `build/android/HALLS_OF_POWER_rg477m.apk` (~30 MB, package `io.github.hyperjank.hallsofpower.rg477m`)
  - Verified locally with `apksigner verify`, `aapt2 dump badging`, arm64 native lib and assets present.
  - CI workflow now installs JDK 17 + Android SDK platform-36/build-tools 36.1.0, runs `tools/export_android_apks.sh`, and uploads/publishes both APKs with the macOS/Linux/launcher assets.
  - Project setting `rendering/textures/vram_compression/import_etc2_astc=true` enabled (Godot 4.8 requires it for Android export; desktop unaffected).
- **Fix:** restored `config/version` so the title screen bottom line shows `V1.6.0 // LINUX`/`ANDROID`/`MACOS` again and the window title carries the version.
- **Still pending from the punch-up/story list (next pass):** full sidekick signature moves (TV cart, mustache crits, binder target call-outs, ticket forms), permanent-record screen + Principal reading it mid-fight, extra crew gimmicks, rest of boss gags, multi-scene cutscene player, and combat variety beyond war crowds/captains (new archetypes/traits).

### What's new in v1.5.0 (inventory character preview, living crew, school announcements, ground flicker)

- **Inventory now has an actual character graphic:** the Gear screen's middle column renders a live 3D **New Kid loadout preview** (rotating, holding your equipped weapon). Click any weapon in the bag and the preview shows the New Kid *trying it on* with a `TRYING // <name>` caption; otherwise it shows `WEARING // <equipped>`. No more stat-sheet-only inventory.
- **Playground ground-tile flicker fixed at the depth-buffer level:** camera near/far changed from 0.08/220 to **0.24/190** (roughly 3× better depth precision at arena distances) and playground/schoolyard overlay gaps were widened while staying under the 6.5 cm ground-FX plane (lawn 1.9 cm, asphalt 3.5–4.2 cm, paint ≤5.4 cm; `GroundHeights` passes all layouts).
- **Crew has voices now (battle barks, not just one line):** each of the six classmates has multiple `wave`, `ko`, `revive`, `bench` and `gift` lines in `data/crew.json`. A rotating active companion calls the next wave; getting knocked out uses a character-specific last word instead of a tooltip; benching and gifting show their reaction in the Crew panel. Examples: Milo's "Milo is DOWN! A tragic loss! He was so handsome!", Priscilla's "Form 12-B, Permission to Have a Recess Incident. Sign here. And here.", Dex's "I've brought three binders. One is just for Kevins."
- **Principal Powers on the loudspeaker:** every territory's first wave now opens with a morning-announcement line from Principal Powers (with a bell chime) that escalates from "Please do not learn their name" to "Whoever has the bells, please give back the bells" and "Let's discuss your permanent record." (12 announcements in `data/encounters.json`).
- **Enemies write you up:** Hall Monitors, Bullies, Dodgeballers and Prefects pop up a petty offense beside the damage when they hit you — `LOITERING`, `LOITERING TOO FAST`, `VISIBLE SOCKS`, `THROWS INSIDE`, `RULE 14-P`, etc.
- **Officer Marge takes her own line literally:** after every charge she now stops for **3 seconds to write herself a ticket** (`TICKET: RUNNING IN HALLWAY`) — your opening.
- **Crew models already distinct since v1.2.1** (six unique kits); the preview and unique ally models are both visible in fights.
- **Not yet (next story pass):** full cutscenes and generated voice files, the TV-cart/mustache/binder sidekick signature moves, and the permanent-record screen; this release lays the announcement/crew-bark foundation. (Permanent-record log exists in Game; surfacing it + a short in-engine opening cutscene + recorded announcer/crew voice clips is the planned next step.)

### What's fixed in v1.4.2 (version label + fullscreen reliability)

- **The bottom-left of the title screen finally shows the real version and platform** (e.g. `V1.4.2 // LINUX`), read from project settings instead of a hardcoded `V1.0`, and the window title is `HALLS OF POWER v1.4.2`. That `1.0` was a stale label on every build — it did not mean the old version was running, but now you can tell at a glance.
- **Fullscreen made reliable on Steam Deck / Gamescope:**
  - Fullscreen is now attempted when *any* Deck signal is present: `SteamDeck` env, DMI `Jupiter`/`Galileo`/`Valve`, **or a 1280×800 / 800×1280 display** (the Deck panel), or `--fullscreen` / `HOP_FULLSCREEN=1`.
  - `_apply_fullscreen()` waits two frames after requesting exclusive fullscreen; if the compositor refuses it (Gamescope sometimes does), it falls back automatically to a **borderless window covering the whole screen**. Logs `HOP_DISPLAY fullscreen=1 borderless=… mode=… size=… screen=…`.
  - **The launcher now always passes `--fullscreen` on Linux** unless `--windowed` is given, so the game no longer depends on hardware detection at all when started via `HOP_Launcher.sh`.
  - F11 / Alt+Enter still toggles; `--windowed` explicitly forces a 1280×720 window.
- **Launcher reliability:** `HOP_Launcher.sh` now prints `Launcher 1.4.2` at startup, and if the GitHub API call fails or is rate-limited it falls back to following the `releases/latest` redirect and downloading `releases/latest/download/HALLS_OF_POWER_linux.zip` directly. Update checks no longer silently give up because of the API.
- **How to get it:** re-download `HOP_Launcher.sh` from this release to your Desktop, mark it executable, run it. It prints `Launcher 1.4.2`, updates the game to v1.4.2, and launches fullscreen. If the title still reads `V1.0` you are definitely looking at the old copy — replace the launcher/install.

### What's fixed in v1.4.1 (Steam Deck controls + fullscreen)

- **Gamepad controls (Steam Deck / Xbox layout):** left stick moves relative to the camera, right stick orbits/pitches the camera; **A** light attack, **X** heavy, **Y** Hall Storm, **B** dash, **LB** snack, **RB** interact/collect, **Start** pause, **Back/View** gear. Bindings are installed at startup on top of the existing keyboard + mouse map, so both work at once.
- **Menus are gamepad-navigable:** all UIKit buttons now accept focus with a visible gold focus ring; D-pad or left stick moves between buttons, **A** activates, **B** closes Inventory / Crew / Pause, **Start** resumes from pause or opens it in battle. When a gamepad is connected (or the first pad input arrives) the first button on the active screen is focused automatically — Title starts focused on **NEW CAMPAIGN** / **CONTINUE**.
- **Fullscreen on Steam Deck:** the game auto-detects Steam Deck hardware (`SteamDeck` env / DMI `Jupiter`/`Galileo`/`Valve`) and starts fullscreen at 1280×800 (640×360 viewport letterboxed with aspect kept). `HOP_Launcher.sh` also passes `--fullscreen` on Deck. Manual toggle: **F11** or **Alt+Enter** at any time; force with `--fullscreen` or `HOP_FULLSCREEN=1` on any Linux box.
- **Steam Input note:** when adding the launcher as a Non-Steam Game, set the controller layout to **Gamepad** (Steam button → Controller Settings → Layout) so the native gamepad map receives stick/button input; or keep the default trackpad-mouse layout and play keyboard/mouse-style.
- **Verified:** `tests/DeckTest.tscn` — all gamepad bindings present (`attack=A`, `heavy=X`, `special=Y`, `dash=B`, `heal=LB`, `interact=RB`, `move_axis=true`, `ui_accept=A`), title autofocus `NEW CAMPAIGN`, fullscreen toggle `0 → 3` and restored. Launcher passes `bash -n` and the release artifacts rebuild on CI.

### What's new in v1.4.0 (Steam Deck, auto-updating launcher, scale, weapon depth)

- **Steam Deck / Linux build:** new Godot 4.8 Linux x86_64 export preset (`HALLS_OF_POWER.x86_64`, single-file embedded PCK) built automatically in the same CI job. Release asset: **`HALLS_OF_POWER_linux.zip`** (75 MB). Runs on SteamOS Desktop Mode (GL Compatibility renderer, 1280×720 window inside the Deck's 1280×800 screen). Keyboard + mouse are the native controls; on Deck use the built-in trackpads/touchscreen or a Bluetooth keyboard/mouse, and add the launcher as a Non-Steam Game for Gaming Mode.
- **Auto-updating launcher for non-technical testers:** **`HOP_Launcher.sh`** (release asset, single file). On every launch it asks GitHub for the latest release tag, compares with the installed version, downloads `HALLS_OF_POWER_linux.zip`, verifies size, extracts to `~/.local/share/halls-of-power`, swaps atomically and starts the game. Keeps saves (Godot `user://` lives separately), works offline with the installed copy, logs to `launcher.log`, shows `zenity`/`kdialog` notifications when available, and supports `--install-shortcut` to place Desktop + app-menu shortcuts and `--update-only`/`--no-update`. Instructions: download it from Releases, mark executable, double-click (Desktop Mode). CI validates the launcher with `bash -n` and ships it with every release.
- **Doors no longer look blocked by half-height accents:** the Room 1A classroom↔hall wainscot panels were drawn straight across both doorways (visual only, but they read as blocked doors). They are now split around the two 1.6 m gaps; new `tests/DoorwayTest.tscn` sweeps a player-sized capsule through both classroom doors and the lobby opening: `DOORS checked=9 all_clear=true`. (Physically the doorways were already clear since v1.0; the visual accent is fixed and regression-tested.)
- **Crowd scale tuning:** horde growth starts at level 6 so early territories stay fair; late battles (Library → Auditorium) field 2–3× more troops, with the finale streaming through the 64-actor cap. Finale numbers after tuning: see `CampusBattleTest` in `DEVELOPMENT.md` / below.

- **No more missing-model gaps — enforced:** new `tools/validate_content.py` is a hard gate run in CI before every export and after `tools/build_assets.sh`. It fails on any dangling reference: weapon/item models, character kits, props, texture buckets, sound/music names, weapon traits, layouts, summon archetypes, encounters, weapon-scale keys, or broken GLB import remaps. `spawn_weapon` now warns loudly instead of silently substituting a meterstick. Validator currently passes: 32 item bases, 4 archetypes, 12 leaders, 16 character kits, 12 weapons, 26 props, 13 layouts, 12 encounters, 12 traits, 27 sfx.
- **Yellow-Turban-scale crowds (≈0.5×):** wave headcount now grows by territory level and streams through a 64-actor crowd cap. crowd growth begins at level 6 (Library onward): Hall Monitors ×(1+0.30·(L−5)), Bullies ×(1+0.10·(L−5)), Dodgeball Snipers ×(1+0.06·(L−5)) capped at 5, Prefects unchanged. Excess enemies queue and enter the arena 6 at a time every 0.35 s as enemies fall; HUD FOES counts queued units, and wave-clear waits for the queue to empty. Boss waves keep their tuned base adds so leader fights stay fair, and clearing a wave restores 18% max HP. Late waves measured 131 kills / 3 waves / ~60 active in CampusBattleTest before the final leaner tuning.
- **Bigger finale campus:** `campus_showdown` scales 1.4× (~80 × 59 m) — larger courtyard, hallways, gym, auditorium and cafeteria for horde fights.
- **Weapon traits & status effects (build depth):** all 12 weapon bases now grant a trait — Steady Hand, Precision, Paper Cuts (Bleed), Heavy Hands, Scholarly (+15% XP), Giant Slayer, Wide Sweep, Foamed (Slow), Showman, Splashdown (AoE), Rally (+15% attack speed / +25% HYPE) and Armor Break (Exposed). Enemies carry Bleed/Slow/Exposed timers with popups and real effects (DoT, speed ×(1−slow), +20% damage taken); every weapon shows its trait and description in the Inventory detail. Assignments live in `data/items.json` + `data/weapon_traits.json`.
- **New regression coverage:** `CombatMechanicsTest` now also verifies `bleed_ticked=true`, `slow_ratio=0.70`, `vuln_ratio=1.20`, `trait=steady`; `validate_content.py` covers the whole reference graph; `CampusBattleTest` confirms crowd streaming, 3 waves, 131 kills and performance at 1.4× campus scale.

### What's new in v1.3.0 (combat character & rebalance)

- **Light jab spam no longer cancels everything.** Poise thresholds: Hall Monitor 0.18, Prefect 0.22, Bully 0.24, Leader 0.40. Light attacks pass 0.06 stun, the third-hit combo finisher 0.22, heavy 0.45, Hall Storm 0.26. Only heavies interrupt leader windups; combo finishers stagger monitors; heavies/Hall Storm crack Bully and Prefect poise.
- **Honor Prefect guard:** frontal light attacks bounce off for 22% damage with no stagger. Heavy attacks or Hall Storm (guard-break) open the guard instantly for 2.8 s, and three blocked hits chip it open. HUD shows a blue guard pip, plus `GUARD` / `GUARD BREAK!` popups.
- **Attack tokens:** at most **three** melee enemies wind up at once; the rest circle. Fights read as dangerous duels instead of a swarm, while ranged units and leader abilities still add pressure.
- **Leaders enrage at 22% HP:** speed +10%, attack cooldown ×0.85, ability cooldown ×0.80, windup ×0.94 — with a roar, red rings, `ENRAGED!` popup and a feed callout. Half-health reinforcements remain.
- **Bouncy dodgeballs:** from level 10, non-leader Dodgeball Snipers' throws reflect once off walls; boss volleys stay direct.
- **Readable warnings:** a yellow `!` appears above every enemy winding up an attack (now that full-HP enemies can be dangerous too); guarded Prefects show a guard pip.
- **Player toned down:** max HP `70 + 11.5·(L−1) + 7·grit` (was 70 + 12 + 7); might → damage coefficient 0.048 (was 0.055); light combo 0.95/1.02/1.28 (was 1.0/1.06/1.32); heavy 1.95× (was 2.05×); Hall Storm pulses 0.82× and cost **60 HYPE** (was 50); snack heals 35% (was 36%); HYPE from hits 3.4 / kills 7.2 (was 4 / 8).
- **Enemies harder, especially late:** HP `base × (1 + 0.20·(L−1) + 0.012·(L−1)²)`, damage `base × (1 + 0.12·(L−1) + 0.007·(L−1)²)`. Prefect swarms are capped at 3 per wave (2 on boss waves) with extra Hall Monitors keeping the headcount; Library earlier had 4 Prefects + 4 Snipers in wave 1.
- **New regression `tests/CombatMechanicsTest.tscn`:** verifies tokens (first 3 true, 4th blocked, released), Prefect guard (22 dmg, no stagger, heavy 100 dmg + guard break), guard chip (opens after 3 blocked hits), monitor/leader poise, enrage (speed 3.0→3.30, ability cooldown 6.0→4.80), and bouncing projectile. Screenshot `combat_v13_boss.png` shows the enrage callout and a windup marker on Deputy Kevin.
- **Verification:** full `CampaignTest` after the final tuning — 12/12 territories, 0 defeats, 411 s at 2× speed, ending shown, zero errors; battle times 18–46 s (mid/late 30–46 s). Earlier tuning runs failed at Little Playground, Library and Computer Lab before enemy damage, Prefect counts and early bosses were brought into line.
- **Why:** v1.2 autopilot runs had 20–35 s fights where light attacks stun-locked every enemy windup. v1.3 makes enemies actually threaten a player who mashes light attack — guards, poise, enrage, tokens and bouncing balls — while keeping the campaign completable.

### What's fixed in v1.2.1

- **Companions now really look different in fights:** `Ally.setup_ally` was passing `(model_key, "ally", …)` to `Actor.setup_actor(team, model, …)` — backwards. Every ally came out as the generic green-hoodie model and its team became `"ally_milo"`/etc., so it was added to a non-existent group instead of `"allies"`. That kept real companions out of enemy target lists, off the minimap/radar, and made the final campaign hard enough to fail on Little Playground.
- Corrected to `setup_actor("ally", model_key, scl, wkey, 0.4)`. Active crew now spawn with their unique models, are in the `"allies"` group with team `"ally"`, can be targeted by enemies, and count on the radar.
- **Regression `tests/CrewBattleTest.tscn`:** spawns a real battle with five active companions and asserts models, team, group membership and that an enemy picks an ally as its target; screenshot `crew_battle_lineup.png`. Full `CampaignTest` rerun is recorded in `DEVELOPMENT.md`.

### What's new in v1.2.0 (whole-school update)

- **A whole-school finale level:** the Auditorium territory now uses a new 57 × 42 m connected campus — courtyard with trees, paths, hopscotch and an exterior stairwell; a locker-lined main hallway; a classroom/arts wing with desks, chalkboards, easels and bookshelves; a gymnasium + aux gym with court paint, hoops, bleachers and banners; a full auditorium with stage, curtains, seating rows and red-carpet aisle; and a cafeteria. Zones have their own floors, roofs, light panels and furniture; the courtyard stays open to the sky under the school facade. Everything is open-plan, so AI and companions cross the entire campus without needing a navmesh. Assignments: `auditorium` territory → `campus_showdown`.
- **Unique companion models:** six new Blender character kits (`ally_milo`, `ally_priscilla`, `ally_dex`, `ally_tank`, `ally_sunny`, `ally_wren`) with distinct builds, hair, glasses, headbands, lanyards and outfits; `data/crew.json` maps each companion to their kit and allies spawn with it. See `ui_crew_lineup.png`.
- **More weapon models/bases:** three new weapons — **Cafeteria Lunch Tray** (wide guard-break swats), **Varsity Tennis Racket** (fast long reach/crit) and **Admin Heavy Stapler** (slow, brutal, guard-break) — bringing the weapon pool to 12 models / 32 bases. Every weapon base resolves to a built GLB.
- **Long-text UI wrap:** the Inventory detail's `VS EQUIPPED` comparison now wraps inside the right-hand box (regression shot `ui_inventory_compare_long.png`); the POWER row is wrapped too. The HUD's HALL STORM caption was shortened so it never competes with the bar label.
- **Charm note:** the PS1 look stays, with the shader grade, mip-mapped nearest textures and richer grass from v1.1. Deeper realism work (higher-res textures, richer character geometry, more props/wear) is the next art pass in `TODO.md`.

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
