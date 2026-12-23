# Asset Pipeline

Everything shipped in `assets/` is generated from source code in `tools/`; there is no hand-authored binary art that cannot be rebuilt. The pipeline targets late-1990s PlayStation 1 constraints: low polygon counts, 64px tiling textures, saturated baked vertex colours, no high-resolution maps and no normal/specular maps.

## Rebuild everything

```bash
./tools/build_assets.sh
```

Equivalent manual steps:

```bash
python3 tools/gen_textures.py                                             # textures + FX sprites + sky
blender -b --python tools/blender_build_assets.py -- weapons             # 9 weapon GLBs
blender -b --python tools/blender_build_assets.py -- props               # 26 prop GLBs
blender -b --python tools/blender_build_assets.py -- chars               # 10 character part-kit GLBs
python3 tools/gen_audio.py                                                # 27 SFX + 3 music loops
"$HOME/.local/godot/Godot_v4.8-stable_linux.x86_64" --headless --path . --import
```

Requirements: Blender 5.x (`blender` on PATH), Python 3 with numpy, Godot 4.8. The Blender script logs a harmless `ModuleNotFoundError: cattrs` from an unrelated Blender add-on registry; exports and exit code are unaffected. `blender_build_assets.py -- all` also works.

All generators are deterministic (fixed seeds) so re-running produces the same asset set. Outputs are committed under `assets/` and under `.gitignore`'d `.godot/` import cache; re-run `--import` after adding files.

---

## 1. Textures — `tools/gen_textures.py`

Pure Python + numpy; PNGs are encoded by a tiny zlib/struct writer (no Pillow dependency). 23 files land in `assets/textures/`:

| Group | Files | Size | Notes |
|---|---|---|---|
| Floors | `floor_linoleum`, `floor_wood`, `floor_tile_blue`, `floor_gym`, `floor_carpet`, `floor_grass`, `floor_asphalt` | 64×64 | Tiling patterns with seams/scuffs/noise; UV scale is controlled per mesh in `GeoBuilder` (`uv_scale`), so one 64px tile can represent 2 m of linoleum or 80 cm of wood plank. |
| Walls | `wall_plaster`, `wall_plaster_blue`, `wall_brick`, `wall_tile`, `metal`, `ceiling`, `wood` | 32–64² | Tinted per face/per layout through vertex colours. |
| Model/fabric | `fabric`, `paper` | 32×32 | Multiplicative weave/paper detail for GLB vertex colours and GeoBuilder detail quads. |
| Emissive | `window_pane` | 32×32 | Used in an `emission: 0.55` material bucket for windows, ceiling panels, menu boards, sconces. |
| FX sprites | `fx_spark`, `fx_glow`, `fx_ring`, `fx_slash`, `fx_blob` | 32–64² RGBA | White alpha masks; colour comes from the material albedo. `fx_blob` is the actor ground shadow. |
| Sky | `sky.png` | 512×256 equirectangular | Gradient, pixel clouds, sun glow; used as a `PanoramaSkyMaterial` on every `WorldEnvironment`. |

Conventions: sRGB PNG, nearest filtering (shader + project default), repeat enabled. No texture is larger than 512px in either axis.

## 2. Blender assets — `tools/blender_build_assets.py`

Runs in Blender 5.2 headless. One shared material `PSXVertex` reads the `Col` colour attribute; all meshes are flat-shaded solid pieces with generated planar-ish UVs for the fabric/paper detail texture. Exports via `bpy.ops.export_scene.gltf(export_format='GLB', export_yup=True, export_apply=True, export_vertex_color='ACTIVE', ...)`.

**Coordinate conventions**

- Blender: `+X` right, `+Y` forward, `+Z` up. After glTF Y-up conversion: `+Y Blender → −Z Godot` (forward), `+Z Blender → +Y Godot` (up).
- Character parts and props face **−Z in Godot** at `rotation.y = 0` (Blender +Y). To face a room on the `+Z` side (away from a wall behind it), rotate 180°.
- Character parts are modelled around their own joint pivot; Godot positions the pivots (hips, torso, head, shoulders, elbows, wrists, hips, knees, ankles).
- Weapon GLBs have their **grip at the origin**, blade/head extending along Blender `+Z` (Godot `+Y`). They are attached to a `WeaponMount` under the right wrist and scaled per weapon in `CharacterModel.WEAPON_SCALE`.

**Character kits** (`assets/models/chars/<model>.glb`, 10 files, ~505–683 faces each)

Node names inside each GLB (lower-cased and looked up by `Assets.get_kit`): `hips`, `torso`, `head`, `upper_arm`, `lower_arm`, `hand`, `upper_leg`, `lower_leg`, `foot`. `CharacterModel` instantiates identical arm/leg meshes on both sides.

| Model | Role | Distinct silhouette cues |
|---|---|---|
| `player` | hero | teal hoodie, messy hair, yellow backpack, red sneakers, yellow sleeve stripe |
| `ally` | recruit | green track jacket, orange cap |
| `hall_monitor` | melee grunt | navy tee, orange sash, navy cap, khaki pants |
| `bully` | bruiser | wider/bulkier (`bulk 1.25`), buzz cut, red shirt, wristbands |
| `dodgeballer` | ranged | slim, spiky hair, headband, glasses, freckles, yellow tee + green shorts |
| `prefect` | elite | purple blazer, gold sash/cap/cuffs, armband |
| `leader_hall` | Deputy Kevin / Officer Marge | bulky hall-monitor boss, gold sash + mustache |
| `leader_playground` | Captain Chad / Brenda / Pete | ponytail, orange varsity jacket, headband, whistle |
| `leader_council` | Bookworm / Admin Admin / Dr. Detention | purple blazer, glasses, lanyard, swept hair |
| `leader_principal` | Dean / Vice Principal / Principal Powers | maroon suit, silver hair, glasses, gold tie, authority crown |

`build_character()` composes parts from parameter dicts in `CHARS` (style, bulk, wide, depth, head width, hair style, cap/glasses/headband/sash/lanyard/tie/whistle/backpack/crown, colour table). Adding a new student faction is a new `CHARS` entry and a rebuild.

**Weapons** (`assets/models/weapons/<key>.glb`, 9 files, 54–168 faces)

`meterstick`, `ruler`, `spork`, `dodgeball`, `encyclopedia`, `plunger`, `broom`, `extinguisher`, `hallpass`. Each is built from boxes/cones/spheres with vertex-colour palette. Item bases reference `model` in `items.json`; leader weapons are mapped in `Enemy.LEADER_WEAPONS`.

**Props** (`assets/models/props/<key>.glb`, 26 files, 42–852 faces)

`desk` (student desk + chair), `teacher_desk`, `locker_bank` (3 lockers), `bookshelf` (with generated book spines), `cafeteria_table` (table + benches), `bench`, `trophy_case`, `vending_machine`, `computer_station` (CRT + tower + keyboard), `art_easel`, `bleachers`, `planter`, `trash_can`, `chalkboard`, `bulletin_board`, `door`, `clock`, `water_fountain`, `basketball_hoop`, `podium`, `stage_curtain`, `tree`, `swing_set`, `bike_rack`, `filing_cabinet`, `flag`.

Props have origin at floor centre (wall items at their mounting centre) and face −Z. `ArenaBuilder.Ctx.prop()` instantiates them with the arena's shader params; `Assets.spawn_prop` overrides every surface with the shared `fabric` vertex-colour material (texture micro-detail × baked vertex colours × the PS1 shader).

**Budgets & conventions**

- Character kit: target ≤ 750 faces (~0.5–0.68k actual), ~1.9 m tall, 18 bones' worth of rigid pivots not a skinned armature.
- Weapon: ≤ 200 faces, ≤ 1.85 m long (broom).
- Prop: typical 60–300 faces; `bookshelf` intentionally up to ~850 for book detail. Hero fixtures in the large rooms (serving counter, reception desk, stage, portrait, court/paint markings) are built procedurally with `GeoBuilder` instead of one-off GLBs.
- All meshes use one shared material per object; no textures are authored in Blender. UVs are generated and only used to sample the 32px `fabric`/`paper` detail.
- No lighting data or animations are exported. Lighting is the shader's job; animation is procedural in `CharacterModel`.

## 3. Audio — `tools/gen_audio.py`

Pure numpy synthesis to 22.05 kHz 16-bit mono WAV in `assets/audio/`.

- **SFX (27):** `swing_light`, `swing_heavy`, `hit_light`, `hit_heavy`, `crit`, `hurt`, `dash`, `special`, `pickup`, `coin`, `heal`, `levelup`, `enemy_down`, `leader_down`, `victory`, `defeat`, `ui_click`, `ui_hover`, `ui_confirm`, `ui_back`, `throw`, `bounce`, `roar`, `slam`, `capture`, `crowd`, `whoosh`.
- **Music (3 loops):** `music_campaign.wav` (104 BPM, 16 bars, funk/schoolyard groove), `music_battle.wav` (138 BPM, 16 bars, driving Am–F–C–G), `music_boss.wav` (152 BPM, 16 bars, Am–F–E). Square/saw/triangle/noise voices, kick/snare/hat, chord pads, arpeggios, hand-written lead phrases, echo folded back at the loop seam. Lengths 25–37 s. `Audio` sets `AudioStreamWAV.LOOP_FORWARD` at load.
- To add a sound: add a generator in `sfx_all()`/`music_all()`, append its name to `Audio.SFX_NAMES`/`MUSIC_NAMES`, rebuild.

## 4. Fonts

Downloaded once from Google Fonts (OFL, licence texts stored beside them) into `assets/fonts/`:

- `Silkscreen-Regular/Bold.ttf` — pixel labels, numbers, HUD micro-text.
- `ChakraPetch-Medium/SemiBold/Bold.ttf` — body copy, names, headings.

## 5. Runtime material & shader assembly

- `Assets.surface_mat(tex_name, params)` merges per-layout params over `DEFAULTS` and caches a `ShaderMaterial` built from `assets/shaders/psx_surface.gdshader` (one cache key per unique parameter set).
- `GeoBuilder` bakes vertex colours in **linear** space (sRGB→linear helper) to match the glTF `COLOR_0` data from Blender; textures use the shader's `source_color` conversion.
- FX/UI sprites use `StandardMaterial3D` (unshaded, nearest, billboard where needed) via `Assets.fx_material()`.
- Character materials are one duplicate of the `fabric` material per character so hit flashes can be animated independently (`model.flash`).

## 6. Adding assets — checklist

1. **New prop:** add a `build_prop` branch + `PROPS` entry in `blender_build_assets.py`; rebuild props. Place it with `c.prop("name", x, z, rot, y, scale)` and add `c.block(...)` only if the AI should not pass through it.
2. **New weapon/equipment base:** model a weapon GLB (optional; non-weapons use a gem visual on the ground), add a `bases[]` entry in `data/items.json` with `model`, `tier`, `req`, `stats`, `flavor`. Add to `CharacterModel.WEAPON_SCALE` if it is unusually long.
3. **New character archetype:** add a `CHARS` entry (same 9 part node names), rebuild chars, add an `archetypes` or `leaders` entry in `enemies.json` with `model`.
4. **New arena:** compose architecture in `ArenaBuilder` from `Ctx.b` buckets + `Ctx.prop`/`Ctx.block`; no new texture is required unless you add one to `gen_textures.py` and `Assets.TEX_NAMES`.
5. Re-run `./tools/build_assets.sh`, then `ArenaTour.tscn` and `FlowTest.tscn` as smoke checks.
