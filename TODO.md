# TODO — HALLS OF POWER

Prioritized backlog. Check items off as they are verified in real runs, not when code merely compiles.

## P0 — Finish the current verification & ship sweep

- [x] Complete `tests/CampaignTest.tscn` rerun (`/tmp/campaign5.log`) after the LOS / doorway-routing / camera-header / ending-refresh fixes: confirm `CAMPAIGN_ENDING shown` with populated report card, `campaign_ending.png` overwritten, 12/12 territories, no script errors or stalls. Record numbers in `DEVELOPMENT.md` → Latest verification.
- [x] Re-run `tests/FlowTest.tscn` after the LOS/routing/camera-header changes (routing adds a few seconds to Room 1A) and re-check `flow_02_battle.png` + `flow_03_result.png`.
- [x] Re-run `tests/UiFlowTest.tscn` after the EndingScreen loadout/font tweak (PASS). `tests/InputTest.tscn` last passed after the health-bar/LOS HUD changes.
- [x] Delete the test save (`Game.delete_save()` / `~/.local/share/godot/app_userdata/HALLS OF POWER/save_campaign.json`) and capture a clean title screenshot ("NO SAVE YET") as `ui_title.png`; keep the saved-title shot as `ui_title_with_save.png`.
- [x] Curate `screenshots/`: delete `_*.png`, `camdebug_*.png`, `hud_clash.png` (use `battle_rm101_clash.png`), `campaign_defeat_little_yard.png.png`, `campaign_timeout*`, `flow_*` intermediate if not needed; keep arena_*, ui_*, input_*, flow_*, campaign_ending/final_map, battle_rm101_clash.
- [ ] `git add -A && git commit` the complete project (local commit prepared; remote destination awaiting owner's chosen name/visibility) (README, docs, DEVELOPMENT, TODO, scripts, data, tools, tests, curated screenshots).

## P1 — Stability & feel

- [ ] General enemy obstacle avoidance: replace beeline + single-layout autopilot waypoints with navmesh or cheap detour steering so enemies never idle against a dividing wall and future multi-room arenas work without special cases. (Currently LOS blocks hitting through walls, so an enemy on the wrong side waits for the player; the autopilot routes Room 1A through doorways.)
- [ ] Move doorway/waypoint data out of `Player._ai_route_dir()` into arena/layout metadata (e.g. `routes` dictionary returned by `ArenaBuilder`) so the autopilot generalizes when new multi-room layouts are added.
- [x] Inventory QoL: EQUIP BEST (all slots), SELL JUNK (all weaker unequipped spares), TRAIN +1 upgrade sink (5 levels, +8% stats each), money shown in header; scrollable detail fixes long-item overflow.
- [ ] Optional further inventory QoL: sort options, bag capacity indicator, multi-open Mystery Locker.
- [ ] Late-game difficulty: the post-tune campaign run was cleared 12/12 with zero defeats by the autopilot at level ≈ territory level. Add difficulty modes (Recess / Detention / Principal's Office) via enemy HP/damage/XP multipliers, and slightly raise late-leader add pressure if playtesters find it easy.
- [ ] Camera clipping into non-colliding decoration (desks, tables, easels): cosmetically ugly when backing into furniture. Consider a small sphere overlap to fade or push camera, or give large desks thin low colliders that don't block actors.
- [ ] Player neutral-pose weapon visibility: weapon reads well during swings but hangs partly behind the shoulder when idle. Consider a slightly outward rest pose and check a rear-camera screenshot.
- [ ] First-visit map hint (click open node, Tab = gear) for players who skip reading the sidebar; the legend covers it but a one-time callout would help.
- [ ] Skirmish reward/reason tooltip on held nodes; currently "SKIRMISH (REPLAY)" + sidebar reward line with "(skirmish 35%)".

- [x] Bigger levels: `LAYOUT_SCALE` enlarges every non-tutorial arena (1.35–1.75×) in geometry, colliders, spawns, bounds, and fog; camera far plane 220.
- [x] Outdoor grass flicker fixed: z-fighting offsets raised (7–17 cm), texture mipmaps enabled + `filter_nearest_mipmap`, richer clumpy grass texture; upright swing sets; colour grade in shader.
- [x] Companion depth: six named classmates in `data/crew.json` with personalities, quotes, perks, unlock territories, gifted gear; `CrewUI` overlay with roster/activation cap 5, gift/return gear, perks feeding stats; allies spawn from active crew. (Still open: per-companion gear *slots* beyond one gift, perk tiers, visual recolours.)
- [x] Allies no longer target or hit through walls (chest-height LOS on target pick, approach and hit resolve).

## P1.5 — Depth roadmap (v1.4 notes: "depth of all kinds", scale 0.5× Yellow Turban)

- [ ] **Campus upgrades shop:** six paid school-wide upgrades (gym pass, library card, vending key, AV room, janitor map, honor roll) in a new `UpgradesUI` panel with save persistence and bonus hooks.
- [ ] **Support / hazard enemy archetypes:** Cheerleader (buffs/heals nearby enemies), Janitor (slow puddles), JROTC shield wall — new kits + behavior code + encounter placement.
- [ ] **Side objectives / destructibles:** smashable vending machines, rescue classmates, capture banners; optional rewards and result-screen ratings (S/A/B).
- [ ] **Crew bonds:** gift/battle-use bond levels unlocking second perks and combo quotes.
- [ ] **True multi-floor spaces:** navmesh or room-graph routing so stairwells/upper floors are playable, plus a school-district-scale layout beyond the 80×59 m campus.
- [ ] **Further scale:** more crowd-LOD/merged mob meshes if 64 simultaneous actors ever drops below 60 fps on lower-end Macs; consider 100-active cap on desktop quality.
- [ ] **Art pass:** higher-res textures, richer character geometry, more set dressing; keep PS1 charm.


- [ ] **Modern/real bar:** raise key floor/wall texture resolution (128–256 px with richer motifs), add character geometry/facial variety, more wear and set dressing, stronger lighting contrast; keep the PS1 charm.
- [ ] **More whole-school layouts:** apply the `campus_showdown` zone pipeline to other late territories (Big Yard outdoor quad/sport fields, Administration two-floor office block); add navmesh or room-graph routing for true multi-room walls and functional stairwells/upper floors.
- [ ] **More weapon models:** new families (stapler already added; consider drafting compass, lunch cart, mop bucket, projector) with distinct silhouettes and attack feel.
- [ ] **Companion depth 2:** per-companion loadout slots beyond one gift, perk tiers, bond levels, more barks and model poses.

## P2 — Content & campaign depth

- [ ] Territory-specific tactical gimmicks: cafeteria tables as cover, gym dodgeballs as hazards, computer-lab alarm spawning prefects, science-lab slip zones, art-room paint slicks, etc. Most arenas are currently "same combat, different layout + leader abilities".
- [ ] Alternate mid-bosses per faction (reuse leader kits with different ability sets) for Skirmish variety and chapter escalation.
- [ ] Pre-battle intel roster: list enemy archetypes/counts and boss abilities in the side panel or result of "intel" so players can prepare gear.
- [ ] More build identity: unique legendary bases with special stat packages (e.g. hallpass with +HYPE, encyclopedia with big arc, plunger with lifesteal) beyond the existing random affix rolls.
- [ ] Chapter-specific guaranteed loot in first-clear rewards at a minimum rarity; verify tier caps by grade.
- [ ] Second save slot / New Game+ (keep gear, reset ownership) once larger content exists.

## P3 — Polish & infrastructure

- [ ] Headless logic tests (no display) for GameData/Game: rarity weights sum, all bases/affix refs resolve, every encounter references valid archetypes, every territory layout has an ArenaBuilder branch, XP curve monotonic, save migration.
- [ ] Settings overlay: music/SFX volume, fullscreen/windowed, key bindings reference; options persisted beside the save.
- [x] macOS release workflow + universal export preset (`.github/workflows/macos-release.yml`, `export_presets.cfg`); Release zip built by CI and linked from README.
- [ ] Optional: Linux/Windows release jobs and a standalone local export script.
- [ ] Object pooling only if enemy counts rise to 60+; 20–30 active with FX runs comfortably.
- [ ] Extra set dressing for library centre and lobby walls (banners/student art) and auditorium backdrop.
- [ ] Remove the benign anchor warning noise by replacing `UIKit.full_rect(self)` + `size = Vector2(640,360)` with plain `position/size` where appropriate.

## Done (verified)

- [x] **v1.5.0:** playground ground flicker depth fix (cam near .24/far 190 + wider overlay gaps, GroundHeights pass); live 3D character/weapon preview in inventory; rotating crew barks (wave/KO/bench/gift) with multi-line data; 12 Principal Powers loudspeaker announcements; enemy offense pop-ups; Officer Marge ticket-writing recovery.

- [x] **v1.4.2:** title bottom-left shows real `V1.4.2 // LINUX` and window title carries version; fullscreen auto-detect includes 1280×800 screen + borderless fallback when Gamescope refuses exclusive mode; launcher prints its version, always passes `--fullscreen` on Linux (unless `--windowed`), and has a direct-download fallback if the GitHub API is unavailable.

- [x] **v1.4.1 Steam Deck:** native gamepad bindings (A/X/Y/B, LB/RB, start/back, left stick, right-stick camera, D-pad/left-stick UI focus + A/B); UIKit buttons focusable with focus ring + auto-focus first button; auto-fullscreen on Steam Deck / `--fullscreen` / F11 / Alt+Enter; launcher passes `--fullscreen`; `DeckTest` PASS.

- [x] **v1.4.0 scale/depth/integrity:** `tools/validate_content.py` CI gate (all model/prop/texture/audio/trait/layout/encounter refs resolve); horde growth + 64-cap streaming spawns + scatter (finale 131 kills, ~60 active peak, 121 s game/59 s real at 2×); campus_showdown scaled 1.4×; weapon traits on all 12 bases + Bleed/Slow/Exposed enemy statuses with UI trait display; `CombatMechanicsTest` status checks PASS.

- [x] **v1.3.0 combat character & rebalance:** poise thresholds so light jabs can't cancel windups; max 3 melee attack tokens; Prefect frontal guard (22%, heavy/3-chip break) with HUD pip; leader enrage at 22% HP; bouncy non-leader dodgeballs from level 10; HUD `!` windup markers; player scaling/damage/special/HP/heal reduced and enemy quadratic HP/damage scaling raised; Prefect waves capped with monitor reinforcements; mid-boss HP/damage eased after tuning; `CombatMechanicsTest` PASS; full `CampaignTest` `/tmp/campaign17.log` 12/12, 0 defeats, 411 s at 2×, zero errors (battles 23–46 s).

- [x] **v1.2.1 hotfix:** fixed swapped `setup_actor(team, model, …)` arguments in `Ally.setup_ally` — active crew now spawn with unique models, join the `"allies"` group (so enemies target them and the radar shows them). New `tests/CrewBattleTest.tscn`: `models_ok=true team_ok=true group_ok=true enemy_target_is_ally=true`; lineup screenshot `crew_battle_lineup.png`.

- [x] **v1.2.0 round:** wrapped `VS EQUIPPED`/`POWER` lines in Inventory detail (long-name regression screenshot); six unique companion kits + `CrewLineup`; three new weapon models/bases (12 weapons / 32 bases, all GLBs present); new 57×42 m `campus_showdown` whole-school finale layout (courtyard, stairwell, hallway, classroom/arts, gym+aux, auditorium, cafeteria) assigned to Auditorium; `CampusBattleTest` victory 45.1 s game/40 kills/zero errors; HUD HALL STORM caption shortened.

- [x] **v1.1.1 hotfix:** outdoor/gym/other ground overlays reduced to a 1–5 cm band after scaling so feet sit on the floor and boss telegraphs/blobs show above it (regression: `GroundHeights`, `all_ok=true`); `hype_regen` added to float upgrade keys so TRAIN no longer zeroes it (regression: `FeatureTest` probe, 0.05 → 0.054).

- [x] **v1.1 playtest round:** bigger scaled arenas; grass z-fight + mipmap shimmer fixes; upright swing sets; weapon aimed outward; scrollable inventory detail + EQUIP BEST + SELL JUNK + TRAIN upgrade + cash display; wrap-safe locker popup; six-companion Crew system (`data/crew.json`, `CrewUI`, perks, gifts, quotes, activation cap 5, `C` hotkey, sidebar button); ally line-of-sight against walls; shader colour grade and richer grass. Verified by `FeatureTest`, `UiFlowTest`, `ArenaTour`, `BoundsTest`, and full `CampaignTest` `/tmp/campaign7.log` (12/12, 1 defeat/retry, 384 s at 2×, level 16, zero script errors).

- [x] Full 12-territory campaign cleared by autopilot **0 defeats** after the 2-ally / Little Playground / XP-curve tune (302 s real at 2×, final level 16; `/tmp/campaign4.log`); first post-balance run had 1 defeat and uncovered the early-game spike.
- [x] Real ending card shown after final victory; `EndingScreen.refresh()` fixed stale zero stats/loadout (verified populated via `UiFlowTest` and visually).
- [x] Ending-card suppression bug (`ending_seen` set on capture) fixed via `campaign_cleared`; resume-ending path covers quitting during the ending.
- [x] `record_battle_stats` now increments `victories`; ending "BATTLES WON" is real.
- [x] FX level-up timer lambdas removed (no `Lambda capture ... freed` errors in campaign run 4/5).
- [x] Manual-input test for mouse look, WASD, light/heavy/dash/special/snack, ESC pause, TAB inventory, hit registration passes.
- [x] Title Continue round-trip, ending → keep playing → map, Mystery Locker purchase + equip popup, inventory open/close verified.
- [x] Camera no longer parks inside the wall header above Room 1A doorways: doorway headers are real colliders; verified with `CameraDebug` (arm shortens 5.4 → ~4.3 m, clear view).
- [x] Autopilot routes through lobby/classroom doorways in Room 1A and now fights inside the classroom instead of swinging at a wall (`battle_rm101_clash.png`).
- [x] Melee and special hits use wall line-of-sight; enemy melee, leader ability starts, ranged attacks and health-bar anchors already did. No more hitting through solid walls.
- [x] Enemy health bars above damaged enemies/leaders, hidden when occluded by a wall.
- [x] Base allies 2 (cap 5), Little Playground waves 2/3 softened, Captain Chad hp 220/dmg 14, XP curve 160 + 170·(L−1), loot chance ×~0.75.
- [x] Admin reception-counter collision removed after a ranged enemy boxed itself into the U-shape.
- [x] Ceiling-sky gap fixed in classroom_wing lobby and hallway atrium; all 12 arenas visually QA'd.
- [x] Public-play regression fixes: sealed both hallway-end wall cracks in Room 1A (plus generic fall/out-of-bounds reset failsafe), disabled affine UV warping (floors no longer swim), softened vertex snapping, added `tests/BoundsTest.tscn` (PASS).
- [x] Result screen compaction (buttons no longer clipped); first-chapter false overlay removed.
- [x] Deterministic asset rebuild verified: `tools/build_assets.sh` exit 0 and every asset hash unchanged.
- [x] `README.md`, `DEVELOPMENT.md`, `TODO.md`, `docs/ARCHITECTURE.md`, `docs/ASSET_PIPELINE.md`, `run.sh`, `tools/build_assets.sh`, `.gitignore`, `.gdignore` files.
