#!/usr/bin/env python3
"""Content integrity gate: no dangling model, prop, texture, sound or data references.

Run before every export (`python3 tools/validate_content.py`); exits non-zero on any gap.
Checks:
  * every GLB has a Godot .import remap whose imported .scn exists;
  * every weapon base model used by items.json exists as a GLB (+ weapon scale keys);
  * every character kit referenced by crew.json / enemies.json / scripts exists as a GLB;
  * every prop key used in arena_builder.gd exists as a props GLB;
  * every texture bucket used by arena_builder.gd exists as a PNG;
  * every sfx/music name used in scripts exists as an audio file and is registered;
  * every weapon trait used by items.json exists in weapon_traits.json;
  * every layout id used by territories.json is handled by ArenaBuilder.build();
  * summon archetypes and leader abilities exist;
  * every encounter references archetypes/leaders that exist;
  * layout cover: every layout function has a root in ArenaBuilder (sanity).
"""
from __future__ import annotations

import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
errors: list[str] = []
warnings: list[str] = []


def load_json(path: str):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except Exception as e:  # noqa: BLE001
        errors.append(f"{path}: cannot parse JSON ({e})")
        return None


def glbs(folder: str) -> set[str]:
    return {os.path.splitext(os.path.basename(p))[0] for p in glob.glob(f"assets/models/{folder}/*.glb")}


def require(cond: bool, message: str) -> None:
    if not cond:
        errors.append(message)


# ---------------------------------------------------------------- 1. GLB imports
for glb in glob.glob("assets/models/**/*.glb", recursive=True):
    imp = glb + ".import"
    if not os.path.exists(imp):
        errors.append(f"{glb}: missing .import")
        continue
    text = open(imp, encoding="utf-8").read()
    dests = re.findall(r'path="res://(\.godot/imported/[^"]+)"', text)
    if not dests:
        errors.append(f"{glb}: .import has no imported scene path")
    if os.path.isdir(".godot/imported"):
        for d in dests:
            if not os.path.exists(d):
                errors.append(f"{glb}: imported scene missing at {d}")

chars = glbs("chars")
weapons = glbs("weapons")
props = glbs("props")

# ---------------------------------------------------------------- 2. items & weapon traits
items = load_json("data/items.json") or {}
bases = items.get("bases", [])
traits = load_json("data/weapon_traits.json") or {}
trait_used: set[str] = set()
for b in bases:
    slot = b.get("slot", "")
    if slot == "weapon":
        model = b.get("model", "")
        require(bool(model), f"items.json base {b.get('id')}: weapon has no model field")
        if model:
            require(model in weapons, f"items.json base {b.get('id')}: weapon model '{model}' has no GLB")
        trait = b.get("trait", "")
        require(bool(trait), f"items.json base {b.get('id')}: weapon has no trait")
        if trait:
            trait_used.add(trait)
            require(trait in traits, f"items.json base {b.get('id')}: trait '{trait}' missing from weapon_traits.json")
all_script_text = "\n".join(open(p, encoding="utf-8").read() for p in glob.glob("scripts/**/*.gd", recursive=True))
for tid, t in traits.items():
    require(bool(t.get("name")) and bool(t.get("desc")), f"weapon_traits.json '{tid}': missing name/desc")
    require(f'"{tid}"' in all_script_text, f"weapon_traits.json '{tid}' is defined but never handled in scripts (dead trait)")
for key in weapons:
    require(key in {b.get("model") for b in bases if b.get("slot") == "weapon"},
            f"weapon GLB '{key}' has no item base referencing it (orphan asset)")

# ---------------------------------------------------------------- 3. character kits
crew = load_json("data/crew.json") or {}
for c in crew.get("companions", []):
    m = c.get("model", "")
    require(m in chars, f"crew.json {c.get('id')}: model '{m}' has no chars GLB")

enemies = load_json("data/enemies.json") or {}
archs = enemies.get("archetypes", {})
leaders = enemies.get("leaders", {})
for aid, a in archs.items():
    m = a.get("model", aid)
    require(m in chars, f"enemies.json archetype '{aid}': model '{m}' has no chars GLB")
    role = a.get("role", "")
    require(role in ("melee", "bruiser", "ranged", "elite", "support"), f"enemies.json archetype '{aid}': bad role '{role}'")
    if "summon_arch" in a:
        require(a["summon_arch"] in archs, f"enemies.json archetype '{aid}': summon_arch '{a['summon_arch']}' unknown")
    if "weapon" in a and a["weapon"]:
        require(a["weapon"] in weapons, f"enemies.json archetype '{aid}': weapon '{a['weapon']}' has no GLB")
for lid, l in leaders.items():
    m = l.get("model", lid)
    require(m in chars, f"enemies.json leader '{lid}': model '{m}' has no chars GLB")
    for ab in l.get("abilities", []):
        require(ab in ("slam", "charge", "volley", "sweep_spin", "double_charge", "tether_yank", "meat_toss", "budget_freeze", "detention_ring", "checkpoint_guard", "floor_polish", "coin_barrage", "citation_strike"), f"enemies.json leader '{lid}': unknown ability '{ab}'")
    if "summon_arch" in l:
        require(l["summon_arch"] in archs, f"enemies.json leader '{lid}': summon_arch '{l['summon_arch']}' unknown")

# script string maps: weapon / kit / prop / bucket references
def read(path: str) -> str:
    return open(path, encoding="utf-8").read()

enemy_gd = read("scripts/battle/enemy.gd")
ally_gd = read("scripts/battle/ally.gd")
cm_gd = read("scripts/battle/character_model.gd")
ab_gd = read("scripts/battle/arena_builder.gd")


def string_values(block: str) -> list[str]:
    return re.findall(r'"([a-z0-9_]+)"', block)


for label, path in (("enemy.gd", "scripts/battle/enemy.gd"), ("ally.gd", "scripts/battle/ally.gd")):
    text = read(path)
    for w in re.findall(r'(?:WEAPONS|LEADER_WEAPONS|ARCH_WEAPONS)\s*:?=\s*\{?[^\n]*', text):
        pass
# explicit weapon maps
def map_values(block: str) -> list[str]:
    return re.findall(r':\s*"([a-z0-9_]+)"', block)


m = re.search(r"LEADER_WEAPONS\s*:=\s*\{(.*?)\}", enemy_gd, re.S)
if m:
    for w in map_values(m.group(1)):
        require(w in weapons, f"enemy.gd LEADER_WEAPONS: '{w}' has no weapon GLB")
m = re.search(r"ARCH_WEAPONS\s*:=\s*\{(.*?)\}", enemy_gd, re.S)
if m:
    for w in map_values(m.group(1)):
        require(w in weapons, f"enemy.gd ARCH_WEAPONS: '{w}' has no weapon GLB")
m = re.search(r"const WEAPONS\s*:=\s*\[(.*?)\]", ally_gd, re.S)
if m:
    for w in string_values(m.group(1)):
        require(w in weapons, f"ally.gd WEAPONS: '{w}' has no weapon GLB")
m = re.search(r"const WEAPON_SCALE\s*:=\s*\{(.*?)\}", cm_gd, re.S)
if m:
    for w in string_values(m.group(1)):
        require(w in weapons, f"character_model.gd WEAPON_SCALE: '{w}' has no weapon GLB")

# direct asset literals in all scripts
for path in glob.glob("scripts/**/*.gd", recursive=True):
    text = read(path)
    for pat, pool, label in (
        (r'spawn_weapon\(\s*"([a-z0-9_]+)"', weapons, "weapon"),
        (r'get_kit\(\s*"([a-z0-9_]+)"', chars, "char kit"),
        (r'spawn_prop\(\s*"([a-z0-9_]+)"', props, "prop"),
    ):
        for key in re.findall(pat, text):
            require(key in pool, f"{path}: {label} literal '{key}' has no GLB")

# props & texture buckets in arena_builder
used_props = set(re.findall(r'c\.prop\(\s*"([a-z0-9_]+)"', ab_gd))
for p in sorted(used_props):
    require(p in props, f"arena_builder.gd: prop '{p}' has no GLB in assets/models/props")
for p in sorted(props - used_props):
    warnings.append(f"prop GLB '{p}' is not used by arena_builder.gd")

used_buckets = set(re.findall(r'\.b\(\s*"([a-z0-9_]+)"\s*\)', ab_gd))
textures = {os.path.splitext(os.path.basename(p))[0] for p in glob.glob("assets/textures/*.png")}
for b in sorted(used_buckets):
    require(b in textures, f"arena_builder.gd: texture bucket '{b}' has no assets/textures/{b}.png")

# ---------------------------------------------------------------- 4. layouts & territories
layouts_handled = set(re.findall(r'"([a-z0-9_]+)"\s*:\s*_[a-z0-9_]+\s*\(', ab_gd))
territories = load_json("data/territories.json") or {}
terr_list = territories.get("territories", territories if isinstance(territories, list) else [])
for t in terr_list:
    lid = t.get("layout", "")
    require(bool(lid), f"territories.json '{t.get('id')}': missing layout")
    if lid:
        require(lid in layouts_handled, f"territories.json '{t.get('id')}': layout '{lid}' not handled by ArenaBuilder")
terr_ids = {t.get("id") for t in terr_list}

enc = load_json("data/encounters.json") or {}
for tid, e in enc.items():
    require(tid in terr_ids, f"encounters.json '{tid}': no matching territory")
    for w in e.get("waves", []):
        for sp in w.get("spawns", []):
            a = sp.get("arch", "")
            require(a in archs, f"encounters.json '{tid}': unknown spawn archetype '{a}'")
        if "leader" in w:
            require(w["leader"] in leaders, f"encounters.json '{tid}': unknown leader '{w['leader']}'")
for tid in sorted(terr_ids):
    require(tid in enc, f"territories.json '{tid}': has no encounter in encounters.json")

# ---------------------------------------------------------------- 5. audio
audio_names = read("scripts/autoload/audio.gd")
m_sfx = re.search(r"SFX_NAMES\s*:?=\s*\[(.*?)\]", audio_names, re.S)
m_mus = re.search(r"MUSIC_NAMES\s*:?=\s*\[(.*?)\]", audio_names, re.S)
sfx_registered = set(string_values(m_sfx.group(1))) if m_sfx else set()
mus_registered = set(string_values(m_mus.group(1))) if m_mus else set()
for path in glob.glob("scripts/**/*.gd", recursive=True):
    text = read(path)
    for n in re.findall(r'Audio\.sfx\(\s*"([a-z0-9_]+)"', text):
        require(n in sfx_registered, f"{path}: sfx '{n}' is not in Audio.SFX_NAMES (silent no-op gap)")
        require(os.path.exists(f"assets/audio/sfx_{n}.wav"), f"{path}: sfx '{n}' missing assets/audio/sfx_{n}.wav")
    for n in re.findall(r'Audio\.play_music\(\s*"([a-z0-9_]+)"', text):
        require(n in mus_registered, f"{path}: music '{n}' is not in Audio.MUSIC_NAMES")
        require(os.path.exists(f"assets/audio/music_{n}.wav"), f"{path}: music '{n}' missing assets/audio/music_{n}.wav")
for n in sorted(sfx_registered):
    require(os.path.exists(f"assets/audio/sfx_{n}.wav"), f"audio.gd: registered sfx '{n}' has no file")
for n in sorted(mus_registered):
    require(os.path.exists(f"assets/audio/music_{n}.wav"), f"audio.gd: registered music '{n}' has no file")

# ---------------------------------------------------------------- report
print(f"validate_content: {len(bases)} item bases, {len(archs)} archetypes, {len(leaders)} leaders, "
      f"{len(chars)} character kits, {len(weapons)} weapons, {len(props)} props, {len(layouts_handled)} layouts, "
      f"{len(enc)} encounters, {len(traits)} traits, {len(sfx_registered)} sfx")
if warnings:
    print(f"warnings ({len(warnings)}):")
    for w in warnings:
        print("  WARN:", w)
if errors:
    print(f"ERRORS ({len(errors)}):")
    for e in errors:
        print("  FAIL:", e)
    sys.exit(1)
print("OK: every referenced model, prop, texture, sound, trait, layout and encounter resolves.")
