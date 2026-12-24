extends Node
## Game - persistent campaign state, progression, inventory/equipment and save/load.
## All gameplay numbers are derived from GameData definitions in get_stats().

signal stats_changed
signal inventory_changed
signal territory_changed
signal level_up(new_level: int)
signal game_loaded

const LEGACY_SAVE_PATH := "user://save_campaign.json"
const SAVE_PATHS := ["user://save_slot1.json", "user://save_slot2.json", "user://save_slot3.json"]
const SAVE_VERSION := 1
const EQUIP_SLOTS := ["weapon", "outfit", "shoes", "charm"]
const ATTRS := ["might", "grit", "speed", "focus"]
const ATTR_INFO := {
	"might": {"name": "MIGHT", "desc": "+5.5% damage & knockback per point"},
	"grit": {"name": "GRIT", "desc": "+7 Max Health per point"},
	"speed": {"name": "SPEED", "desc": "+0.07 move & +2% attack speed per point"},
	"focus": {"name": "FOCUS", "desc": "+1.2% crit, +2.5% Hype gain per point"}
}
const MYSTERY_LOCKER_COST := 40

var state: Dictionary = {}
var last_save_ok: bool = false


func _ready() -> void:
	if state.is_empty():
		state = _default_state()
	_install_gamepad_bindings()


func _has_action_key(action: String, keycode: int) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and (e.physical_keycode == keycode or e.keycode == keycode):
			return true
	return false


func _bind_joy_button(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		return
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton and int(e.button_index) == button:
			return
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.device = -1
	InputMap.action_add_event(action, ev)


func _bind_joy_axis(action: String, axis: int, value: float) -> void:
	if not InputMap.has_action(action):
		return
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadMotion and int(e.axis) == axis and absf(float(e.axis_value) - value) < 0.01:
			return
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	ev.device = -1
	InputMap.action_add_event(action, ev)


func _install_gamepad_bindings() -> void:
	# Steam Deck / Xbox-style layout. Keyboard + mouse bindings stay untouched.
	for act in ["jump", "sprint", "heelys"]:
		if not InputMap.has_action(act):
			InputMap.add_action(act)
	if not _has_action_key("jump", KEY_SPACE):
		var jk := InputEventKey.new()
		jk.physical_keycode = KEY_SPACE
		InputMap.action_add_event("jump", jk)
	if not _has_action_key("sprint", KEY_SHIFT):
		var sk := InputEventKey.new()
		sk.physical_keycode = KEY_SHIFT
		InputMap.action_add_event("sprint", sk)
	if not _has_action_key("heelys", KEY_V):
		var hk := InputEventKey.new()
		hk.physical_keycode = KEY_V
		InputMap.action_add_event("heelys", hk)
	_bind_joy_button("jump", JOY_BUTTON_A)
	_bind_joy_axis("attack", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_bind_joy_button("heavy_attack", JOY_BUTTON_X)
	_bind_joy_button("special_attack", JOY_BUTTON_Y)
	_bind_joy_button("dash", JOY_BUTTON_B)
	_bind_joy_button("heal", JOY_BUTTON_LEFT_SHOULDER)
	_bind_joy_button("interact", JOY_BUTTON_RIGHT_SHOULDER)
	_bind_joy_axis("sprint", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_bind_joy_button("heelys", JOY_BUTTON_LEFT_STICK)
	_bind_joy_button("pause_menu", JOY_BUTTON_START)
	_bind_joy_button("inventory", JOY_BUTTON_BACK)
	_bind_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_bind_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_bind_joy_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_bind_joy_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	# menu navigation (Godot's built-in ui_* actions)
	_bind_joy_button("ui_accept", JOY_BUTTON_A)
	_bind_joy_button("ui_cancel", JOY_BUTTON_B)
	_bind_joy_button("ui_up", JOY_BUTTON_DPAD_UP)
	_bind_joy_button("ui_down", JOY_BUTTON_DPAD_DOWN)
	_bind_joy_button("ui_left", JOY_BUTTON_DPAD_LEFT)
	_bind_joy_button("ui_right", JOY_BUTTON_DPAD_RIGHT)
	_bind_joy_axis("ui_up", JOY_AXIS_LEFT_Y, -1.0)
	_bind_joy_axis("ui_down", JOY_AXIS_LEFT_Y, 1.0)
	_bind_joy_axis("ui_left", JOY_AXIS_LEFT_X, -1.0)
	if has_node("/root/Settings"):
		get_node("/root/Settings").call("apply_pad_bindings")
	_bind_joy_axis("ui_right", JOY_AXIS_LEFT_X, 1.0)


func _default_state() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"profile": {
			"name": "New Kid",
			"level": 1,
			"xp": 0,
			"attr_points": 0,
			"attrs": {"might": 1, "grit": 1, "speed": 1, "focus": 1},
			"money": 0
		},
		"inventory": [],
		"equipment": {"weapon": "", "outfit": "", "shoes": "", "charm": ""},
		"owned": [],
		"cleared": {},
		"ranks": {},
		"cutscenes": {},
		"times": {},
		"ng_plus": 0,
		"active_territory": "",
		"chronicle": [],
		"flags": {"intro_seen": false, "ending_seen": false},
		"crew_active": ["milo", "priscilla"],
		"crew_gear": {},
		"stats": {"kills": 0, "battles": 0, "victories": 0, "deaths": 0, "playtime": 0.0, "loot_found": 0, "damage_dealt": 0.0},
		"playtime": 0.0
	}


func save_path() -> String:
	var sl: int = 1
	if has_node("/root/Settings"):
		sl = int(get_node("/root/Settings").save_slot)
	return str(SAVE_PATHS[clampi(sl - 1, 0, 2)])


func _migrate_legacy_save() -> void:
	# Old single-save format -> slot 1; leave the original in place as a backup.
	if FileAccess.file_exists(LEGACY_SAVE_PATH) and not FileAccess.file_exists(SAVE_PATHS[0]):
		var txt: String = FileAccess.get_file_as_string(LEGACY_SAVE_PATH)
		if txt.length() > 2:
			var f := FileAccess.open(SAVE_PATHS[0], FileAccess.WRITE)
			if f != null:
				f.store_string(txt)
				f.close()


func has_save() -> bool:
	return FileAccess.file_exists(save_path())


func peek_save_summary() -> Dictionary:
	if not has_save():
		return {}
	var f := FileAccess.open(save_path(), FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("profile"):
		return {}
	var p: Dictionary = parsed.get("profile", {})
	var owned: Array = parsed.get("owned", [])
	return {"level": int(p.get("level", 1)), "owned": owned.size(), "name": str(p.get("name", "New Kid"))}


func new_game() -> void:
	state = _default_state()
	# Starter kit: one common item per slot, with a soft tutorial-friendly roll.
	var starters := [
		["weapon", "meterstick", "Trusty Meterstick"],
		["outfit", "hoodie", "Trusty School Hoodie"],
		["shoes", "sneakers", "Everyday Sneakers"],
		["charm", "eraser", "Lucky Eraser"]
	]
	for s in starters:
		var it: Dictionary = GameData.roll_item(1, {"base_id": s[1], "rarity": "common", "slot": s[0]})
		if s[0] == "weapon":
			it["name"] = s[2]
		state["inventory"].append(it)
		state["equipment"][s[0]] = it["id"]
	log_event("A nobody walks into Room 1A. The legend begins.")
	emit_signal("stats_changed")
	emit_signal("inventory_changed")
	emit_signal("territory_changed")
	save_game()


func save_game() -> bool:
	state["version"] = SAVE_VERSION
	if FileAccess.file_exists(save_path()):
		var oldtxt: String = FileAccess.get_file_as_string(save_path())
		if oldtxt.length() > 2:
			var bf := FileAccess.open(save_path() + ".bak", FileAccess.WRITE)
			if bf != null:
				bf.store_string(oldtxt)
				bf.close()
	var f := FileAccess.open(save_path(), FileAccess.WRITE)
	if f == null:
		last_save_ok = false
		push_error("Could not open save file for writing")
		return false
	f.store_string(JSON.stringify(state, "\t"))
	f.close()
	last_save_ok = true
	return true


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(save_path(), FileAccess.READ)
	if f == null:
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Save file is not a dictionary")
		return false
	var defaults := _default_state()
	# shallow fill of any new top-level keys from newer builds
	for k in defaults.keys():
		if not parsed.has(k):
			parsed[k] = defaults[k]
	for k in defaults["profile"].keys():
		if not parsed["profile"].has(k):
			parsed["profile"][k] = defaults["profile"][k]
	for k in defaults["profile"]["attrs"].keys():
		if not parsed["profile"]["attrs"].has(k):
			parsed["profile"]["attrs"][k] = 1
	for k in defaults["equipment"].keys():
		if not parsed["equipment"].has(k):
			parsed["equipment"][k] = ""
	for k in defaults["stats"].keys():
		if not parsed["stats"].has(k):
			parsed["stats"][k] = defaults["stats"][k]
	state = parsed
	_normalize_state()
	emit_signal("stats_changed")
	emit_signal("inventory_changed")
	emit_signal("territory_changed")
	emit_signal("game_loaded")
	return true


func _normalize_state() -> void:
	var p: Dictionary = state["profile"]
	p["level"] = int(p.get("level", 1))
	p["xp"] = int(p.get("xp", 0))
	p["attr_points"] = int(p.get("attr_points", 0))
	p["money"] = int(p.get("money", 0))
	for a in ATTRS:
		p["attrs"][a] = int(p["attrs"].get(a, 1))
	if not state.has("owned") or typeof(state["owned"]) != TYPE_ARRAY:
		state["owned"] = []
	if not state.has("cleared") or typeof(state["cleared"]) != TYPE_DICTIONARY:
		state["cleared"] = {}
	if not state.has("ranks") or typeof(state["ranks"]) != TYPE_DICTIONARY:
		state["ranks"] = {}
	if not state.has("cutscenes") or typeof(state["cutscenes"]) != TYPE_DICTIONARY:
		state["cutscenes"] = {}
	if not state.has("times") or typeof(state["times"]) != TYPE_DICTIONARY:
		state["times"] = {}
	if typeof(state.get("inventory")) != TYPE_ARRAY:
		state["inventory"] = []
	if typeof(state.get("chronicle")) != TYPE_ARRAY:
		state["chronicle"] = []
	if typeof(state.get("crew_active")) != TYPE_ARRAY:
		state["crew_active"] = ["milo", "priscilla"]
	if typeof(state.get("crew_gear")) != TYPE_DICTIONARY:
		state["crew_gear"] = {}
	# strip any broken inventory references from equipment
	for slot in EQUIP_SLOTS:
		var eid := str(state["equipment"].get(slot, ""))
		if eid != "" and get_item(eid).is_empty():
			state["equipment"][slot] = ""
	# numeric cleanup for item stats (JSON turns ints into floats)
	for it in state["inventory"]:
		if typeof(it) != TYPE_DICTIONARY:
			continue
		if not it.has("stats") or typeof(it["stats"]) != TYPE_DICTIONARY:
			it["stats"] = {}
		if not it.has("affixes"):
			it["affixes"] = []


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path()))


# ------------------------------------------------------------------ queries
func profile() -> Dictionary:
	return state.get("profile", {})


func level() -> int:
	return int(profile().get("level", 1))


func xp() -> int:
	return int(profile().get("xp", 0))


func xp_needed() -> int:
	return GameData.xp_to_next(level())


func attr_points() -> int:
	return int(profile().get("attr_points", 0))


func money() -> int:
	return int(profile().get("money", 0))


func attrs() -> Dictionary:
	return profile().get("attrs", {"might": 1, "grit": 1, "speed": 1, "focus": 1})


func inventory() -> Array:
	return state.get("inventory", [])


func get_item(item_id: String) -> Dictionary:
	for it in inventory():
		if it.get("id", "") == item_id:
			return it
	return {}


func equipped_id(slot: String) -> String:
	return str(state.get("equipment", {}).get(slot, ""))


func get_equipped(slot: String) -> Dictionary:
	var id := equipped_id(slot)
	if id == "":
		return {}
	return get_item(id)


func is_equipped(item_id: String) -> bool:
	return equipped_id_for(item_id) != ""


func equipped_id_for(item_id: String) -> String:
	for slot in EQUIP_SLOTS:
		if equipped_id(slot) == item_id:
			return slot
	return ""


func owned() -> Array:
	return state.get("owned", [])


func is_owned(tid: String) -> bool:
	return owned().has(tid)


func is_available(tid: String) -> bool:
	if is_owned(tid) or not GameData.territories.has(tid):
		return false
	var t: Dictionary = GameData.territory(tid)
	for req in t.get("requires", []):
		if not is_owned(str(req)):
			return false
	if bool(t.get("start", false)):
		return true
	for c in t.get("connections", []):
		if is_owned(str(c)):
			return true
	return false


func is_locked(tid: String) -> bool:
	return not is_owned(tid) and not is_available(tid)


func availability_reason(tid: String) -> String:
	if is_owned(tid):
		return "HELD"
	if is_available(tid):
		return "CAN DEPLOY"
	var t: Dictionary = GameData.territory(tid)
	var missing: Array = []
	for req in t.get("requires", []):
		if not is_owned(str(req)):
			missing.append(str(GameData.territory(str(req)).get("name", req)))
	if missing.is_empty():
		return "Needs a bordering territory"
	return "First take: " + ", ".join(missing)


func available_territories() -> Array:
	var out: Array = []
	for tid in GameData.territory_order:
		if is_available(tid):
			out.append(tid)
	return out


func next_recommended() -> String:
	var best := ""
	for tid in GameData.territory_order:
		if is_available(tid):
			if best == "" or int(GameData.territory(tid).get("level", 1)) < int(GameData.territory(best).get("level", 1)):
				best = tid
	return best


func highest_cleared_level() -> int:
	var best := 0
	for tid in owned():
		best = max(best, int(GameData.territory(str(tid)).get("level", 1)))
	return best


func unlocked_grade_cap() -> int:
	var g := 1
	for tid in owned():
		g = max(g, int(GameData.territory(str(tid)).get("grade", 1)))
	return min(4, g)


func owned_count() -> int:
	return owned().size()


func total_territories() -> int:
	return GameData.territory_order.size()


func grade_progress(grade_id: int) -> Array:
	var total := 0
	var held := 0
	for tid in GameData.territory_order:
		if int(GameData.territory(tid).get("grade", 0)) == grade_id:
			total += 1
			if is_owned(tid):
				held += 1
	return [held, total]


func campaign_complete() -> bool:
	return is_owned("auditorium")


func route_ids() -> Array:
	var seen: Array = []
	for tid in GameData.territory_order:
		var rid: String = str(GameData.territory(str(tid)).get("route_id", ""))
		if rid != "" and not seen.has(rid):
			seen.append(rid)
	return seen


func route_name(rid: String) -> String:
	for tid in GameData.territory_order:
		var t: Dictionary = GameData.territory(str(tid))
		if str(t.get("route_id", "")) == rid:
			return str(t.get("route_name", rid))
	return rid


func route_progress(rid: String) -> Array:
	var total: int = 0
	var held: int = 0
	for tid in GameData.territory_order:
		var t: Dictionary = GameData.territory(str(tid))
		if str(t.get("route_id", "")) == rid:
			total += 1
			if is_owned(str(tid)):
				held += 1
	return [held, total]


func route_visited(rid: String) -> bool:
	var prog: Array = route_progress(rid)
	return int(prog[0]) > 0


func route_complete(rid: String) -> bool:
	for tid in GameData.territory_order:
		var t: Dictionary = GameData.territory(str(tid))
		if str(t.get("route_id", "")) == rid and bool(t.get("route_final", false)):
			return is_owned(str(tid))
	return false


func mark_route_clear(rid: String) -> void:
	if rid == "":
		return
	if not state.has("routes") or typeof(state["routes"]) != TYPE_DICTIONARY:
		state["routes"] = {}
	if not bool(state["routes"].get(rid, false)):
		state["routes"][rid] = true
		log_event("Route cleared: %s." % route_name(rid))


func owned_in_grade(grade_id: int) -> int:
	return int(grade_progress(grade_id)[0])


func log_event(text: String) -> void:
	if not state.has("chronicle"):
		state["chronicle"] = []
	state["chronicle"].append(text)
	while state["chronicle"].size() > 30:
		state["chronicle"].pop_front()


func recent_events(n: int = 4) -> Array:
	var c: Array = state.get("chronicle", [])
	return c.slice(max(0, c.size() - n))


# ------------------------------------------------------------------ bonuses & derived stats
func get_bonuses() -> Dictionary:
	var b := {"max_hp": 0.0, "damage_pct": 0.0, "armor": 0.0, "crit": 0.0, "move_speed": 0.0, "lifesteal": 0.0,
		"attack_speed": 0.0, "hype_gain": 0.0, "hype_regen": 0.0, "special_power": 0.0, "special_cost": 0.0,
		"loot_luck": 0.0, "xp_bonus": 0.0, "snacks": 0.0, "allies": 0.0}
	for tid in owned():
		var t: Dictionary = GameData.territory(str(tid))
		var tb: Dictionary = t.get("bonus", {})
		for k in tb.keys():
			if k == "attr_points":
				continue
			b[k] = float(b.get(k, 0.0)) + float(tb[k])
	# active crew perks (each companion has one fixed passive)
	for c in active_companions():
		var pk: String = str(c.get("perk_key", ""))
		if b.has(pk):
			b[pk] = float(b.get(pk, 0.0)) + float(c.get("perk_value", 0.0))
	return b


func _gear_totals() -> Dictionary:
	var tot := {"armor": 0.0, "max_hp": 0.0, "might": 0.0, "grit": 0.0, "focus": 0.0, "damage_pct": 0.0, "crit": 0.0,
		"attack_speed": 0.0, "move_speed": 0.0, "lifesteal": 0.0, "hype_gain": 0.0, "hype_regen": 0.0,
		"special_power": 0.0, "special_cost": 0.0, "loot_luck": 0.0, "xp_bonus": 0.0}
	for slot in EQUIP_SLOTS:
		var it := get_equipped(slot)
		if it.is_empty():
			continue
		var st: Dictionary = it.get("stats", {})
		for k in st.keys():
			if tot.has(k):
				tot[k] = float(tot[k]) + float(st[k])
	return tot


func get_stats() -> Dictionary:
	var p := profile()
	var lvl := level()
	var a := attrs()
	var gear := _gear_totals()
	var bon := get_bonuses()
	var might := float(int(a.get("might", 1))) + float(gear["might"])
	var grit := float(int(a.get("grit", 1))) + float(gear["grit"])
	var speed := float(int(a.get("speed", 1)))
	var focus := float(int(a.get("focus", 1))) + float(gear["focus"])

	var weapon := get_equipped("weapon")
	var wst: Dictionary = weapon.get("stats", {})
	var wbase: Dictionary = GameData.base(str(weapon.get("base", "")))
	var damage_mult := 1.0 + 0.048 * might + float(gear["damage_pct"]) + float(bon["damage_pct"])
	var max_hp := 70.0 + 11.5 * float(lvl - 1) + 7.0 * grit + float(gear["max_hp"]) + float(bon["max_hp"])
	var crit := clampf(0.04 + 0.012 * focus + float(gear["crit"]) + float(bon["crit"]), 0.0, 0.75)
	var move_speed := 5.4 + 0.07 * speed + float(gear["move_speed"]) + float(bon["move_speed"])
	var attack_speed := 1.0 + 0.02 * speed + float(gear["attack_speed"]) + float(bon["attack_speed"])
	var armor := float(gear["armor"]) + float(bon["armor"])
	var reduction := clampf(armor / (armor + 45.0), 0.0, 0.65)
	var special_cost_mod := clampf(float(gear["special_cost"]) + float(bon["special_cost"]), 0.0, 0.65)
	var weapon_dmg := 5.0
	var wrate := 1.0
	if not weapon.is_empty():
		weapon_dmg = maxf(1.0, round(float(wst.get("damage", 10)) * damage_mult))
		wrate = float(wst.get("attack_rate", 1.0)) * attack_speed
	var wtrait: String = str(wbase.get("trait", "none"))
	if wtrait == "rally":
		wrate *= 1.15
	var warc: float = float(wst.get("arc", 105.0))
	if wtrait == "wide":
		warc *= 1.2
	var wknock: float = float(wst.get("knock", 5.0)) + might * 0.25
	if wtrait == "heavy_knock":
		wknock *= 1.3
	return {
		"level": lvl,
		"might": int(round(might)), "grit": int(round(grit)), "speed": int(round(speed)), "focus": int(round(focus)),
		"might_f": might, "grit_f": grit, "speed_f": speed, "focus_f": focus,
		"max_hp": int(round(max_hp)),
		"damage_mult": damage_mult,
		"weapon_damage": weapon_dmg,
		"weapon_damage_pct": float(gear["damage_pct"]) + float(bon["damage_pct"]),
		"attack_rate": wrate,
		"reach": float(wst.get("reach", 2.8)),
		"arc": warc,
		"knock": wknock,
		"weapon_trait": wtrait,
		"guard_break": float(wst.get("guard_break", 0.0)),
		"weapon_model": str(wst.get("model", wbase.get("model", "meterstick"))),
		"weapon_name": str(weapon.get("name", "Bare Hands")),
		"weapon_rarity": str(weapon.get("rarity", "common")),
		"weapon_base": str(weapon.get("base", "meterstick")),
		"crit": crit,
		"crit_mult": 1.75 + 0.01 * focus,
		"move_speed": move_speed,
		"attack_speed": attack_speed,
		"armor": armor,
		"damage_reduction": reduction,
		"lifesteal": float(gear["lifesteal"]) + float(bon["lifesteal"]),
		"hype_max": 100.0,
		"special_cost": roundf(60.0 * (1.0 - special_cost_mod)),
		"special_cost_mod": special_cost_mod,
		"special_power": 1.0 + float(gear["special_power"]) + float(bon["special_power"]),
		"hype_gain": 1.0 + 0.025 * focus + float(gear["hype_gain"]) + float(bon["hype_gain"]),
		"hype_regen": 1.4 + 0.05 * focus + float(gear["hype_regen"]) + float(bon["hype_regen"]),
		"loot_luck": float(gear["loot_luck"]) + float(bon["loot_luck"]),
		"xp_mult": 1.0 + float(gear["xp_bonus"]) + float(bon["xp_bonus"]),
		"snacks": 1 + int(round(float(bon["snacks"]))),
		"allies": min(5, 2 + int(round(float(bon["allies"])))),
		"armor_only": armor
	}


func get_weapon_base_stats(item: Dictionary) -> Dictionary:
	return item.get("stats", {})


# ------------------------------------------------------------------ progression actions
func gain_xp(raw_amount: float) -> Dictionary:
	var st := get_stats()
	var amount := raw_amount * float(st.get("xp_mult", 1.0))
	var p := profile()
	p["xp"] = float(p.get("xp", 0)) + amount
	var levels_gained := 0
	while float(p["xp"]) >= float(GameData.xp_to_next(int(p["level"]))):
		p["xp"] = float(p["xp"]) - float(GameData.xp_to_next(int(p["level"])))
		p["level"] = int(p["level"]) + 1
		p["attr_points"] = int(p.get("attr_points", 0)) + 2
		levels_gained += 1
		log_event("Reached Level %d! (+2 attribute points)" % int(p["level"]))
		emit_signal("level_up", int(p["level"]))
	if levels_gained > 0:
		emit_signal("stats_changed")
	return {"gained": int(round(amount)), "levels": levels_gained, "level": int(p["level"])}


func gain_money(amount: int) -> void:
	if amount == 0:
		return
	var p := profile()
	p["money"] = int(p.get("money", 0)) + amount


func allocate_attr(attr: String) -> bool:
	if not ATTRS.has(attr) or attr_points() <= 0:
		return false
	var p := profile()
	p["attr_points"] = int(p["attr_points"]) - 1
	p["attrs"][attr] = int(p["attrs"].get(attr, 1)) + 1
	emit_signal("stats_changed")
	return true


func add_item(item: Dictionary, auto_equip: bool = false) -> Dictionary:
	if item.is_empty():
		return {}
	state["inventory"].append(item)
	state["stats"]["loot_found"] = int(state["stats"].get("loot_found", 0)) + 1
	var slot := str(item.get("slot", ""))
	var equipped_now := false
	var old_power := 0.0
	var cur := get_equipped(slot)
	if not cur.is_empty():
		old_power = GameData.item_power(cur)
	var new_power := GameData.item_power(item)
	if auto_equip or equipped_id(slot) == "":
		state["equipment"][slot] = item["id"]
		equipped_now = true
	emit_signal("inventory_changed")
	if equipped_now:
		emit_signal("stats_changed")
	return {"auto_equipped": equipped_now, "power": new_power, "old_power": old_power, "upgrade": new_power > old_power}


func equip(item_id: String) -> bool:
	var it := get_item(item_id)
	if it.is_empty():
		return false
	var slot := str(it.get("slot", ""))
	if not EQUIP_SLOTS.has(slot):
		return false
	if equipped_id(slot) == item_id:
		return false
	state["equipment"][slot] = item_id
	emit_signal("inventory_changed")
	emit_signal("stats_changed")
	return true


func sell_item(item_id: String) -> bool:
	if is_equipped(item_id):
		return false
	var it := get_item(item_id)
	if it.is_empty():
		return false
	var price: int = max(5, int(round(float(it.get("value", 10)) * 0.45)))
	var inv: Array = state["inventory"]
	for i in inv.size():
		if inv[i].get("id", "") == item_id:
			inv.remove_at(i)
			gain_money(price)
			log_event("Sold %s for %d lunch money." % [it.get("name", "item"), price])
			emit_signal("inventory_changed")
			emit_signal("stats_changed")
			return true
	return false


# ------------------------------------------------------------------ crew / companions
const CREW_CAP := 5

var _crew_line_turns: Dictionary = {}
var _crew_last_idx: Dictionary = {}

func crew_moment_line(id: String, moment: String, vars: Dictionary = {}) -> String:
	var c: Dictionary = GameData.companion(id)
	var lines: Array = c.get("lines", {}).get(moment, [])
	if lines.is_empty():
		return ""
	var key: String = id + ":" + moment
	var idx: int = int(_crew_line_turns.get(key, randi() % lines.size()))
	_crew_line_turns[key] = int((idx + 1) % lines.size())
	_crew_last_idx[key] = idx
	var txt: String = str(lines[idx % lines.size()])
	for k in vars.keys():
		txt = txt.replace("{" + str(k) + "}", str(vars[k]))
	return txt


func crew_last_index(id: String, moment: String) -> int:
	return int(_crew_last_idx.get(id + ":" + moment, 0))


func companion_unlocked(id: String) -> bool:
	var c: Dictionary = GameData.companion(id)
	if c.is_empty():
		return false
	var u: String = str(c.get("unlock", "start"))
	return u == "start" or owned().has(u)


func available_companions() -> Array:
	var out: Array = []
	for c in GameData.companions_list:
		if companion_unlocked(str(c.get("id", ""))):
			out.append(c)
	return out


func active_companions() -> Array:
	var avail: Array = available_companions()
	var by_id := {}
	for c in avail:
		by_id[str(c.get("id", ""))] = c
	var out: Array = []
	for cid in state.get("crew_active", []):
		if by_id.has(str(cid)) and out.size() < CREW_CAP:
			out.append(by_id[str(cid)])
	if out.is_empty():
		for c in avail:
			if out.size() < 2:
				out.append(c)
	return out


func set_companion_active(id: String, make_active: bool) -> bool:
	if not companion_unlocked(id):
		return false
	var cur: Array = []
	for c in active_companions():
		cur.append(str(c.get("id", "")))
	if make_active:
		if cur.has(id):
			return true
		if cur.size() >= CREW_CAP:
			return false
		cur.append(id)
	else:
		if not cur.has(id):
			return true
		if cur.size() <= 1:
			return false
		cur.erase(id)
	state["crew_active"] = cur
	emit_signal("stats_changed")
	return true


func companion_gear(id: String) -> Dictionary:
	return state.get("crew_gear", {}).get(id, {})


func companion_combat_bonus(id: String) -> Dictionary:
	var g: Dictionary = companion_gear(id)
	var pw: float = GameData.item_power(g) if not g.is_empty() else 0.0
	return {"power": pw, "damage_mult": 1.0 + pw * 0.004, "hp_mult": 1.0 + pw * 0.006}


func gift_companion(id: String, item_id: String) -> Dictionary:
	if not companion_unlocked(id) or is_equipped(item_id):
		return {}
	var it: Dictionary = get_item(item_id)
	if it.is_empty():
		return {}
	var inv: Array = state["inventory"]
	for i in inv.size():
		if str(inv[i].get("id", "")) == item_id:
			inv.remove_at(i)
			break
	var cg: Dictionary = state.get("crew_gear", {})
	var old: Dictionary = cg.get(id, {})
	if not old.is_empty():
		inv.append(old)
	cg[id] = it
	state["crew_gear"] = cg
	log_event("Gifted %s to %s." % [GameData.display_name(it), str(GameData.companion(id).get("name", id))])
	emit_signal("inventory_changed")
	emit_signal("stats_changed")
	return {"item": it, "old": old}


func auto_gift_best(id: String) -> Dictionary:
	if not companion_unlocked(id):
		return {}
	var best: Dictionary = {}
	var best_p: float = -1.0
	for it in inventory():
		var iid: String = str(it.get("id", ""))
		if is_equipped(iid):
			continue
		var slot: String = str(it.get("slot", ""))
		var cur: Dictionary = get_equipped(slot)
		# never give away an upgrade for the player's own slot
		if not cur.is_empty() and GameData.item_power(it) > GameData.item_power(cur) * 1.005:
			continue
		var p: float = GameData.item_power(it)
		if p > best_p:
			best_p = p
			best = it
	if best.is_empty():
		return {}
	return gift_companion(id, str(best.get("id", "")))


func take_back_companion_gear(id: String) -> bool:
	var cg: Dictionary = state.get("crew_gear", {})
	if not cg.has(id):
		return false
	var it: Dictionary = cg[id]
	cg.erase(id)
	state["crew_gear"] = cg
	state["inventory"].append(it)
	emit_signal("inventory_changed")
	emit_signal("stats_changed")
	return true


func equip_best() -> Dictionary:
	var changed: Array = []
	for slot in EQUIP_SLOTS:
		var cur: Dictionary = get_equipped(slot)
		var cur_p: float = GameData.item_power(cur) if not cur.is_empty() else 0.0
		var best: Dictionary = cur
		for it in inventory():
			if str(it.get("slot", "")) != slot:
				continue
			if best.is_empty() or GameData.item_power(it) > GameData.item_power(best) * 1.002:
				best = it
		if not best.is_empty() and str(best.get("id", "")) != str(cur.get("id", "")):
			if equip(str(best.get("id", ""))):
				changed.append("%s → %s" % [slot, GameData.display_name(best)])
	if not changed.is_empty():
		log_event("Equipped best gear: " + ", ".join(changed))
		save_game()
	return {"changed": changed.size(), "detail": changed}


func sell_junk() -> Dictionary:
	# Sell every unequipped item that is not an upgrade for its slot. Keeps real sidegrades +
	# anything stronger than what you wear, so the bag stops being a pile of duplicates.
	var ids: Array = []
	for it in inventory():
		var iid: String = str(it.get("id", ""))
		if iid == "" or is_equipped(iid):
			continue
		var slot: String = str(it.get("slot", ""))
		if not EQUIP_SLOTS.has(slot):
			continue
		var cur: Dictionary = get_equipped(slot)
		if cur.is_empty():
			continue
		if GameData.item_power(it) <= GameData.item_power(cur) * 1.005:
			ids.append(iid)
	var earned := 0
	var count := 0
	for iid in ids:
		var it: Dictionary = get_item(str(iid))
		if it.is_empty() or is_equipped(str(iid)):
			continue
		var price: int = max(5, int(round(float(it.get("value", 10)) * 0.45)))
		if sell_item(str(iid)):
			earned += price
			count += 1
	if count > 0:
		log_event("Sold %d spare item%s for %d lunch money." % [count, "" if count == 1 else "s", earned])
		save_game()
	return {"count": count, "money": earned}


func upgrade_item(item_id: String) -> bool:
	var it: Dictionary = get_item(item_id)
	if it.is_empty():
		return false
	var u: int = int(it.get("upg", 0))
	if u >= GameData.MAX_UPGRADE:
		return false
	var cost: int = GameData.upgrade_cost(it)
	if cost <= 0 or money() < cost:
		return false
	var p := profile()
	p["money"] = int(p["money"]) - cost
	# Each level adds 8% to every stat on the item, so upgrades stay relevant at any tier.
	var st: Dictionary = it.get("stats", {})
	var float_keys := ["crit", "damage_pct", "attack_rate", "attack_speed", "move_speed", "lifesteal", "hype_gain", "hype_regen", "special_power", "special_cost", "loot_luck", "xp_bonus", "reach", "knock", "guard_break"]
	for k in st.keys():
		var v: float = float(st[k]) * 1.08
		if k in float_keys:
			st[k] = v
		else:
			st[k] = int(round(v))
	it["stats"] = st
	it["upg"] = u + 1
	it["value"] = int(round(float(it.get("value", 10)) * 1.2))
	log_event("Upgraded %s to +%d for %d lunch money." % [str(it.get("name", "gear")), u + 1, cost])
	emit_signal("inventory_changed")
	emit_signal("stats_changed")
	save_game()
	return true


func mystery_locker_cost() -> int:
	return MYSTERY_LOCKER_COST + 8 * owned_count()


func buy_mystery_item() -> Dictionary:
	var cost: int = mystery_locker_cost()
	if money() < cost:
		return {}
	var p := profile()
	p["money"] = int(p["money"]) - cost
	var ilvl: int = max(level(), highest_cleared_level()) + 1
	var it: Dictionary = GameData.roll_item(ilvl, {"min_rarity": "uncommon", "grade": unlocked_grade_cap(), "luck": float(get_stats().get("loot_luck", 0.0)) + 0.15})
	var res := add_item(it, false)
	log_event("Opened a Mystery Locker: %s [%s]" % [it.get("name", "?"), GameData.rarity(it.get("rarity", "common")).get("name", "?")])
	res["item"] = it
	emit_signal("stats_changed")
	return res


func capture_territory(tid: String) -> Dictionary:
	var t: Dictionary = GameData.territory(tid)
	if t.is_empty():
		return {"new": false}
	var newly := not is_owned(tid)
	var first_clear: bool = not state["cleared"].has(tid)
	state["cleared"][tid] = int(state["cleared"].get(tid, 0)) + 1
	if newly:
		state["owned"].append(tid)
		var bonus: Dictionary = t.get("bonus", {})
		var ap := int(bonus.get("attr_points", 0))
		if ap > 0:
			profile()["attr_points"] = int(profile().get("attr_points", 0)) + ap
		log_event("Captured %s from the %s!" % [t.get("name", tid), GameData.faction(str(t.get("faction", ""))).get("name", "?")])
		if tid == "auditorium":
			state["flags"]["campaign_cleared"] = true
			log_event("PRINCIPAL POWERS DEFEATED. Pinecrest Middle School is yours.")
		emit_signal("territory_changed")
		emit_signal("stats_changed")
	return {"new": newly, "first_clear": first_clear, "bonus_text": str(t.get("bonus_text", ""))}


const RANK_ORDER := {"C": 1, "B": 2, "A": 3, "S": 4}
var active_modifier: String = "none"
const MODIFIERS := ["none", "no_snacks", "heelys_only", "swordless"]
const MODIFIER_LABELS := {"none": "NONE", "no_snacks": "NO SNACKS", "heelys_only": "HEELYS ONLY", "swordless": "SWORDLESS"}


func cycle_modifier() -> String:
	var i: int = MODIFIERS.find(active_modifier)
	active_modifier = str(MODIFIERS[(i + 1) % MODIFIERS.size()])
	return active_modifier


func modifier_label() -> String:
	return str(MODIFIER_LABELS.get(active_modifier, "NONE"))


func rank_key(tid: String, modifier: String = "") -> String:
	var m: String = modifier if modifier != "" else "none"
	return tid if (m == "" or m == "none") else "%s@%s" % [tid, m]


func best_rank(tid: String, modifier: String = "") -> String:
	return str(state.get("ranks", {}).get(rank_key(tid, modifier), ""))


func record_rank(tid: String, rank: String, modifier: String = "") -> bool:
	if not state.has("ranks") or typeof(state["ranks"]) != TYPE_DICTIONARY:
		state["ranks"] = {}
	var key: String = rank_key(tid, modifier)
	var prev: String = str(state["ranks"].get(key, ""))
	if prev != "" and int(RANK_ORDER.get(prev, 0)) >= int(RANK_ORDER.get(rank, 0)):
		return false
	state["ranks"][key] = rank
	var mod_tag: String = "" if (modifier == "" or modifier == "none") else " [%s]" % str(MODIFIER_LABELS.get(modifier, modifier))
	log_event("Earned rank %s%s in %s." % [rank, mod_tag, str(GameData.territory(tid).get("name", tid))])
	if rank == "S" and prev != "S" and mod_tag == "":
		gain_money(120)
		log_event("S-rank bonus: +$120 for %s." % str(GameData.territory(tid).get("name", tid)))
	elif rank == "S" and prev != "S":
		gain_money(40)
	return true


func best_time(tid: String) -> float:
	return float(state.get("times", {}).get(tid, -1.0))


func record_time(tid: String, seconds: float) -> bool:
	if not state.has("times") or typeof(state["times"]) != TYPE_DICTIONARY:
		state["times"] = {}
	var prev: float = float(state["times"].get(tid, -1.0))
	if prev > 0.0 and prev <= seconds:
		return false
	state["times"][tid] = seconds
	return true


func has_seen_cutscene(id: String) -> bool:
	if not state.has("cutscenes") or typeof(state["cutscenes"]) != TYPE_DICTIONARY:
		state["cutscenes"] = {}
	return bool(state["cutscenes"].get(id, false))


func mark_cutscene(id: String) -> void:
	if not state.has("cutscenes") or typeof(state["cutscenes"]) != TYPE_DICTIONARY:
		state["cutscenes"] = {}
	state["cutscenes"][id] = true


func start_ng_plus() -> void:
	if int(state.get("ng_plus", 0)) == 0:
		state["normal_ranks"] = state.get("ranks", {}).duplicate(true)
		state["normal_times"] = state.get("times", {}).duplicate(true)
	state["ng_plus"] = int(state.get("ng_plus", 0)) + 1
	state["owned"] = ["rm101"]
	state["cleared"] = {}
	state["cutscenes"] = {}
	state["ranks"] = {}
	state["times"] = {}
	log_event("New Game+ cycle %d started. Gear, crew and stats carried over." % int(state["ng_plus"]))
	save_game()


func record_battle_stats(kills: int, damage: float, died: bool = false) -> void:
	var s: Dictionary = state["stats"]
	s["kills"] = int(s.get("kills", 0)) + kills
	s["damage_dealt"] = float(s.get("damage_dealt", 0.0)) + damage
	s["battles"] = int(s.get("battles", 0)) + 1
	if died:
		s["deaths"] = int(s.get("deaths", 0)) + 1
	else:
		s["victories"] = int(s.get("victories", 0)) + 1


func add_playtime(seconds: float) -> void:
	state["playtime"] = float(state.get("playtime", 0.0)) + seconds


func set_flag(key: String, value) -> void:
	state["flags"][key] = value


func get_flag(key: String, default_value = null):
	return state.get("flags", {}).get(key, default_value)


func debug_summary() -> String:
	return "Level %d (%d/%d XP) | money %d | owned %d/%d | inv %d" % [level(), xp(), xp_needed(), money(), owned_count(), total_territories(), inventory().size()]
