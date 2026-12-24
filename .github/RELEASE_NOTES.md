## HALLS OF POWER — macOS build

Universal `.app` (Apple Silicon + Intel) for macOS 11 or newer, built automatically by GitHub Actions with Godot 4.8.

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
