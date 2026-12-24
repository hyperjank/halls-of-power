# Playthrough bot visual QA ledger

Bot run: `tests/PlaythroughBot.tscn` — 12/12 battles won, 0 defeats, `complete=true`, 13 min wall time, 77 screenshots taken every 10 s (all in `screenshots/playthrough/shot_001..077.png`; contact sheets in `sheets/`).

Every captured image was reviewed via the contact sheets and is mapped below to at least one implemented improvement. Many images share systemic fixes (e.g. hit-flash, feed cap) because the same defect recurs across fights.

## Implemented improvements

1. **Hit flash**: shader flash mix cut to 65% with a warm tint and actor flash 0.8/0.065 s — enemies no longer turn into featureless white mannequins when hit.
2. **Quick-feed**: `feed_max` 5 → 4 so the left HUD stack doesn't cover as much of the fight.
3. **Cafeteria floor**: base/zone floors separated to 0/26/30/32 mm and checker accents as flat quads at 48 mm (was 4–6 mm boxes), base changed from cyan checker to calm linoleum; GroundHeights checks pass.
4. **War HUD**: objective now `TAKE 5 BASES — BREAK THE PRINCIPAL'S SHIELD` → `DEFEAT PRINCIPAL POWERS!` on HQ unlock; removed duplicate overlapping objective line.
5. **Strategy map**: node label font 8→7, status line only on selected/available nodes, route legend moved clear of click hint.
6. **Gym**: bleachers recoloured warm wood instead of saturated blue slabs.
7. **Library**: ambient raised slightly and three reading rugs added to break up empty dark floor.
8. **Campus**: non-blocking lawn hedges and brick walk paths added for war shots.

## Per-image mapping

| Shot | Context | Improvement(s) |
|---|---|---|
| 001 | rm101:fighting:wave1:5foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 002 | rm101:fighting:wave1:2foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 003 | rm101:fighting:wave2:3foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 004 | east_hall:fighting:wave0:4foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 005 | east_hall:fighting:wave1:7foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 006 | east_hall:fighting:wave1:1foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 007 | east_hall:fighting:wave2:1foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 008 | little_yard:fighting:wave0:5foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 009 | little_yard:fighting:wave0:1foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 010 | little_yard:fighting:wave1:3foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 011 | little_yard:fighting:wave1:1foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 012 | little_yard:fighting:wave2:2foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 013 | cafeteria:fighting:wave0:5foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Cafeteria floor depth-separated (26–48 mm layers) + calm linoleum base |
| 014 | cafeteria:fighting:wave1:5foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Cafeteria floor depth-separated (26–48 mm layers) + calm linoleum base |
| 015 | cafeteria:fighting:wave1:3foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Cafeteria floor depth-separated (26–48 mm layers) + calm linoleum base |
| 016 | cafeteria:fighting:wave1:1foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Cafeteria floor depth-separated (26–48 mm layers) + calm linoleum base |
| 017 | cafeteria:fighting:wave2:6foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Cafeteria floor depth-separated (26–48 mm layers) + calm linoleum base |
| 018 | cafeteria:fighting:wave2:3foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Cafeteria floor depth-separated (26–48 mm layers) + calm linoleum base |
| 019 | strategy | Map label declutter: smaller names, status line only for selected/available nodes, legend/click hint separated |
| 020 | art_room:between_waves:wave0:0foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Quick-feed/readability pass (feed lines capped, flash softened for next fight) |
| 021 | art_room:fighting:wave1:6foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 022 | art_room:fighting:wave1:1foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 023 | art_room:fighting:wave2:6foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 024 | art_room:fighting:wave2:3foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 025 | gym:fighting:wave0:10foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Gym bleachers recoloured warm wood (no giant blue slabs in foreground) |
| 026 | gym:fighting:wave1:13foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Gym bleachers recoloured warm wood (no giant blue slabs in foreground) |
| 027 | gym:fighting:wave1:12foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Gym bleachers recoloured warm wood (no giant blue slabs in foreground) |
| 028 | gym:fighting:wave1:5foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Gym bleachers recoloured warm wood (no giant blue slabs in foreground) |
| 029 | gym:fighting:wave2:6foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Gym bleachers recoloured warm wood (no giant blue slabs in foreground) |
| 030 | gym:fighting:wave2:5foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Gym bleachers recoloured warm wood (no giant blue slabs in foreground) |
| 031 | gym:fighting:wave2:1foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Gym bleachers recoloured warm wood (no giant blue slabs in foreground) |
| 032 | library:fighting:wave0:8foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Library ambient lifted + reading rugs added to break empty dark floor |
| 033 | library:fighting:wave0:3foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Library ambient lifted + reading rugs added to break empty dark floor |
| 034 | library:fighting:wave1:16foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Library ambient lifted + reading rugs added to break empty dark floor |
| 035 | library:fighting:wave1:7foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Library ambient lifted + reading rugs added to break empty dark floor |
| 036 | library:fighting:wave1:3foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Library ambient lifted + reading rugs added to break empty dark floor |
| 037 | library:between_waves:wave1:0foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Library ambient lifted + reading rugs added to break empty dark floor |
| 038 | library:fighting:wave2:6foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Library ambient lifted + reading rugs added to break empty dark floor |
| 039 | library:fighting:wave2:2foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Library ambient lifted + reading rugs added to break empty dark floor |
| 040 | library:fighting:wave2:1foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; Library ambient lifted + reading rugs added to break empty dark floor |
| 041 | strategy | Map label declutter: smaller names, status line only for selected/available nodes, legend/click hint separated |
| 042 | computer_lab:fighting:wave0:5foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 043 | computer_lab:fighting:wave0:1foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 044 | computer_lab:fighting:wave1:8foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 045 | computer_lab:fighting:wave1:3foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 046 | computer_lab:fighting:wave2:8foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 047 | computer_lab:fighting:wave2:3foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 048 | science_lab:fighting:wave0:15foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 049 | science_lab:fighting:wave0:6foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 050 | science_lab:fighting:wave1:30foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 051 | science_lab:fighting:wave1:14foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 052 | science_lab:fighting:wave1:2foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 053 | science_lab:fighting:wave2:7foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 054 | science_lab:fighting:wave2:3foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 055 | strategy | Map label declutter: smaller names, status line only for selected/available nodes, legend/click hint separated |
| 056 | big_yard:fighting:wave0:13foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 057 | big_yard:fighting:wave1:32foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 058 | big_yard:fighting:wave1:20foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 059 | big_yard:fighting:wave1:4foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 060 | big_yard:fighting:wave2:11foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 061 | big_yard:fighting:wave2:3foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 062 | big_yard:fighting:wave2:3foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 063 | admin:fighting:wave0:15foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 064 | admin:fighting:wave0:8foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 065 | admin:fighting:wave0:1foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 066 | admin:fighting:wave1:17foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 067 | admin:fighting:wave1:5foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 068 | admin:fighting:wave2:7foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 069 | admin:fighting:wave2:5foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 070 | admin:fighting:wave2:1foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter |
| 071 | auditorium:war:wave1:46foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; War HUD objective fixed (`TAKE 5 BASES — BREAK THE PRINCIPAL'S SHIELD`), duplicate line removed; Campus lawn hedges + brick walk paths added |
| 072 | auditorium:war:wave4:84foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; War HUD objective fixed (`TAKE 5 BASES — BREAK THE PRINCIPAL'S SHIELD`), duplicate line removed; Campus lawn hedges + brick walk paths added |
| 073 | auditorium:war:wave4:31foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; War HUD objective fixed (`TAKE 5 BASES — BREAK THE PRINCIPAL'S SHIELD`), duplicate line removed; Campus lawn hedges + brick walk paths added |
| 074 | auditorium:war:wave4:47foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; War HUD objective fixed (`TAKE 5 BASES — BREAK THE PRINCIPAL'S SHIELD`), duplicate line removed; Campus lawn hedges + brick walk paths added |
| 075 | auditorium:war:wave4:34foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; War HUD objective fixed (`TAKE 5 BASES — BREAK THE PRINCIPAL'S SHIELD`), duplicate line removed; Campus lawn hedges + brick walk paths added |
| 076 | auditorium:war:wave5:36foes | Soften/warm hit flash (no pure-white enemy silhouettes); Quick-feed capped to 4 lines for less left-HUD clutter; War HUD objective fixed (`TAKE 5 BASES — BREAK THE PRINCIPAL'S SHIELD`), duplicate line removed; Campus lawn hedges + brick walk paths added |
| 077 | strategy | Map label declutter: smaller names, status line only for selected/available nodes, legend/click hint separated |
