extends Node
## GameData - loads and resolves all data-driven definitions (items, enemies, territories, encounters)
## and implements the loot roller and enemy scaling. No persistent state lives here.

var items: Dictionary = {}
var enemies: Dictionary = {}
var territories_data: Dictionary = {}
var encounters: Dictionary = {}

var bases: Dictionary = {}        # base id -> definition
var bases_by_slot: Dictionary = {} # slot -> [base defs]
var rarities: Array = []
var rarity_by_id: Dictionary = {}
var affixes: Dictionary = {}
var grades: Array = []
var grade_by_id: Dictionary = {}
var factions: Dictionary = {}
var territories: Dictionary = {}   # territory id -> definition
var territory_order: Array = []
var archetypes: Dictionary = {}
var leaders: Dictionary = {}
var allies: Dictionary = {}
var companions_list: Array = []
var weapon_traits: Dictionary = {}

var rng := RandomNumberGenerator.new()
var _uid_counter: int = 0


func _ready() -> void:
	rng.randomize()
	load_all()


func load_all() -> void:
	items = _load_json("res://data/items.json")
	enemies = _load_json("res://data/enemies.json")
	territories_data = _load_json("res://data/territories.json")
	encounters = _load_json("res://data/encounters.json")
	var crew_data: Dictionary = _load_json("res://data/crew.json")
	companions_list = crew_data.get("companions", [])
	weapon_traits = _load_json("res://data/weapon_traits.json")

	rarities = items.get("rarities", [])
	rarity_by_id.clear()
	for r in rarities:
		rarity_by_id[r["id"]] = r
	bases.clear()
	bases_by_slot.clear()
	for b in items.get("bases", []):
		bases[b["id"]] = b
		if not bases_by_slot.has(b["slot"]):
			bases_by_slot[b["slot"]] = []
		bases_by_slot[b["slot"]].append(b)
	affixes = items.get("affixes", {})

	grades = territories_data.get("grades", [])
	grade_by_id.clear()
	for g in grades:
		grade_by_id[int(g["id"])] = g
	factions = territories_data.get("factions", {})
	territories.clear()
	territory_order.clear()
	for t in territories_data.get("territories", []):
		territories[t["id"]] = t
		territory_order.append(t["id"])

	archetypes = enemies.get("archetypes", {})
	leaders = enemies.get("leaders", {})
	allies = enemies.get("allies", {})


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Missing data file: " + path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Bad JSON in " + path)
		return {}
	return parsed


# ------------------------------------------------------------------ lookups
func base(id: String) -> Dictionary:
	return bases.get(id, {})


func rarity(id: String) -> Dictionary:
	return rarity_by_id.get(id, rarities[0] if rarities.size() > 0 else {"id": "common", "name": "Common", "color": "#d9dde2", "affixes": 0, "mult": 1.0, "value": 1.0})


func rarity_index(id: String) -> int:
	for i in rarities.size():
		if rarities[i]["id"] == id:
			return i
	return 0


func rarity_color(id: String) -> Color:
	return Color(str(rarity(id).get("color", "#ffffff")))


func grade(id: int) -> Dictionary:
	return grade_by_id.get(id, {})


func territory(id: String) -> Dictionary:
	return territories.get(id, {})


func faction(id: String) -> Dictionary:
	return factions.get(id, {"name": "Unknown", "short": "???", "color": "#888888"})


func encounter(territory_id: String) -> Dictionary:
	return encounters.get(territory_id, {})


func leader(id: String) -> Dictionary:
	return leaders.get(id, {})


func xp_to_next(level: int) -> int:
	return 160 + (level - 1) * 170


func slot_name(slot: String) -> String:
	match slot:
		"weapon": return "WEAPON"
		"outfit": return "OUTFIT"
		"shoes": return "SHOES"
		"charm": return "CHARM"
	return slot.to_upper()


# ------------------------------------------------------------------ enemy scaling
func scaled_enemy(base_def: Dictionary, level: int, is_leader: bool = false) -> Dictionary:
	var d: Dictionary = base_def.duplicate(true)
	d["base_hp"] = float(d.get("hp", 40))
	d["base_damage"] = float(d.get("damage", 8))
	var steps: float = float(level - 1)
	d["hp"] = roundf(float(d["base_hp"]) * (1.0 + 0.20 * steps + 0.012 * steps * steps))
	d["damage"] = roundf(float(d["base_damage"]) * (1.0 + 0.12 * steps + 0.007 * steps * steps))
	# Kill XP is deliberately tuned down: territory rewards + gear multipliers carry the curve.
	d["xp"] = int(round(float(d.get("xp", 10)) * 0.5 * (1.0 + 0.12 * (level - 1))))
	var money = d.get("money", [1, 3])
	d["money"] = [int(round(money[0] * (1.0 + 0.05 * (level - 1)))), int(round(money[1] * (1.0 + 0.05 * (level - 1))))]
	d["level"] = level
	d["is_leader"] = is_leader
	return d


func archetype_scaled(arch_id: String, level: int) -> Dictionary:
	if not archetypes.has(arch_id):
		push_error("Unknown archetype: " + arch_id)
		return {}
	var d = scaled_enemy(archetypes[arch_id], level, false)
	d["arch"] = arch_id
	return d


func leader_scaled(leader_id: String, level: int) -> Dictionary:
	if not leaders.has(leader_id):
		push_error("Unknown leader: " + leader_id)
		return {}
	var d = scaled_enemy(leaders[leader_id], level, true)
	d["arch"] = "leader"
	d["leader_id"] = leader_id
	d["name"] = d.get("name", "Leader")
	return d


# ------------------------------------------------------------------ loot rolling
func roll_item(item_level: int, opts: Dictionary = {}) -> Dictionary:
	item_level = max(1, item_level)
	var grade_cap: int = int(opts.get("grade", 4))
	var luck: float = float(opts.get("luck", 0.0))
	var slot_filter: String = str(opts.get("slot", ""))
	var min_rarity: String = str(opts.get("min_rarity", "common"))
	var forced_rarity: String = str(opts.get("rarity", ""))
	var forced_base: String = str(opts.get("base_id", ""))

	# --- rarity selection
	var r_idx := 0
	if forced_rarity != "" and rarity_by_id.has(forced_rarity):
		r_idx = rarity_index(forced_rarity)
	else:
		var weights: Array = []
		var total := 0.0
		for i in rarities.size():
			var r: Dictionary = rarities[i]
			var w := float(r.get("weight", 1.0))
			if i < rarity_index(min_rarity):
				w = 0.0
			elif i > 0:
				# luck tilts the high end without making commons vanish
				w *= 1.0 + luck * (0.6 + i * 0.45)
				if i >= 2:
					w *= 1.0 + max(0, grade_cap - 1) * 0.10
			weights.append(w)
			total += w
		var roll := rng.randf() * total
		var acc := 0.0
		for i in weights.size():
			acc += weights[i]
			if roll <= acc:
				r_idx = i
				break
	var rarity_def: Dictionary = rarities[r_idx]

	# --- base selection
	var pool: Array = []
	if forced_base != "" and bases.has(forced_base):
		pool = [bases[forced_base]]
	else:
		if slot_filter == "":
			pool = items.get("bases", []).duplicate()
		else:
			pool = (bases_by_slot.get(slot_filter, []) as Array).duplicate()
		var filtered: Array = []
		for b in pool:
			if int(b.get("tier", 1)) > grade_cap:
				continue
			if int(b.get("req", 1)) > item_level + 2:
				continue
			filtered.append(b)
		if filtered.is_empty():
			# fallback: anything of this slot, respecting tier first
			for b in pool:
				if int(b.get("tier", 1)) <= grade_cap:
					filtered.append(b)
		if filtered.is_empty():
			filtered = (bases_by_slot.get("weapon", []) as Array).duplicate()
		pool = filtered
	var base_def: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
	var ilvl_f: float = float(item_level)
	var rmult: float = float(rarity_def.get("mult", 1.0))

	# --- stats
	var stats: Dictionary = {}
	var bstats: Dictionary = base_def.get("stats", {})
	for key in bstats.keys():
		var v = bstats[key]
		match str(key):
			"damage":
				stats[key] = int(round(float(v) * (1.0 + 0.155 * (ilvl_f - 1.0)) * rmult))
			"armor":
				stats[key] = max(1, int(round(float(v) * (1.0 + 0.13 * (ilvl_f - 1.0)) * (0.92 + (rmult - 1.0) * 0.8))))
			"max_hp":
				stats[key] = int(round(float(v) * (1.0 + 0.135 * (ilvl_f - 1.0)) * (0.92 + (rmult - 1.0) * 0.8)))
			_:
				stats[key] = v

	# --- affixes
	var n_aff: int = int(rarity_def.get("affixes", 0))
	var chosen: Array = []
	var aff_keys: Array = affixes.keys()
	while chosen.size() < n_aff and chosen.size() < aff_keys.size():
		var weights: Array = []
		var total := 0.0
		for k in aff_keys:
			var w := float(affixes[k].get("weight", 5.0))
			if chosen.has(k):
				w = 0.0
			weights.append(w)
			total += w
		var roll := rng.randf() * total
		var acc := 0.0
		for i in aff_keys.size():
			acc += weights[i]
			if roll <= acc and weights[i] > 0.0:
				chosen.append(aff_keys[i])
				break
	var affix_list: Array = []
	for k in chosen:
		var ad: Dictionary = affixes[k]
		var raw: float = rng.randf_range(float(ad.get("min", 1)), float(ad.get("max", 2))) + float(ad.get("per_level", 0.0)) * (ilvl_f - 1.0) * 0.55
		var is_pct: bool = bool(ad.get("pct", false))
		var is_flat: bool = bool(ad.get("flat", false))
		var val: float
		if is_pct:
			val = round(raw * 10.0) / 1000.0  # e.g. 0.047
		elif is_flat:
			val = round(raw * 100.0) / 100.0  # e.g. 0.23 flat move speed
		else:
			val = float(max(1, int(round(raw))))
		affix_list.append({"id": k, "value": val})
		stats[k] = float(stats.get(k, 0.0)) + val

	# --- name
	var used_prefix := ""
	var used_suffix := ""
	var name_parts := []
	if affix_list.size() >= 1:
		var a0: Dictionary = affixes[affix_list[0]["id"]]
		if affix_list.size() == 1 and rng.randf() < 0.45:
			used_suffix = str(a0.get("suffix", ""))
		else:
			used_prefix = str((a0.get("prefix", ["Odd"]) as Array)[rng.randi_range(0, (a0.get("prefix", ["Odd"]) as Array).size() - 1)])
	if affix_list.size() >= 2:
		var a1: Dictionary = affixes[affix_list[1]["id"]]
		used_suffix = str(a1.get("suffix", ""))
	var nm: String = str(base_def.get("name", "Thing"))
	if used_prefix != "":
		name_parts.append(used_prefix)
	name_parts.append(nm)
	if used_suffix != "":
		name_parts.append("of " + used_suffix)
	# Curated legendary titles for the golden hall pass, otherwise the affix name is already loud enough.
	var final_name := " ".join(name_parts)

	_uid_counter += 1
	var uid := "it_%d_%d_%d" % [rng.randi_range(1000, 9999), _uid_counter, rng.randi_range(10, 99)]
	var value := int(round((12.0 + item_level * 6.0) * float(rarity_def.get("value", 1.0)) * (0.8 + 0.25 * float(base_def.get("tier", 1)))))
	return {
		"id": uid,
		"base": base_def["id"],
		"slot": base_def["slot"],
		"name": final_name,
		"rarity": rarity_def["id"],
		"level": item_level,
		"stats": stats,
		"affixes": affix_list,
		"value": value,
		"flavor": base_def.get("flavor", ""),
		"model": base_def.get("model", "")
	}


## Human-readable line for a stat key/value on an item.
func stat_line(key: String, value) -> String:
	match key:
		"damage": return "DMG %d" % int(value)
		"attack_rate": return "Speed %.2fx" % float(value)
		"reach": return "Reach %.1fm" % float(value)
		"arc": return "Arc %d°" % int(value)
		"knock": return "Knockback %d" % int(round(float(value)))
		"armor": return "Armor %d" % int(value)
		"max_hp": return "Max Health +%d" % int(value)
		"might": return "Might +%d" % int(value)
		"grit": return "Grit +%d" % int(value)
		"focus": return "Focus +%d" % int(value)
		"damage_pct": return "Damage +%d%%" % int(round(float(value) * 100.0))
		"crit": return "Crit +%d%%" % int(round(float(value) * 100.0))
		"attack_speed": return "Attack Speed +%d%%" % int(round(float(value) * 100.0))
		"move_speed": return "Move Speed +%.2f" % float(value)
		"lifesteal": return "Life Steal +%d%%" % int(round(float(value) * 100.0))
		"hype_gain": return "Hype Gain +%d%%" % int(round(float(value) * 100.0))
		"hype_regen": return "Hype Regen +%d%%" % int(round(float(value) * 100.0))
		"loot_luck": return "Loot Luck +%d%%" % int(round(float(value) * 100.0))
		"xp_bonus": return "XP Gain +%d%%" % int(round(float(value) * 100.0))
		"special_power": return "Special Power +%d%%" % int(round(float(value) * 100.0))
		"special_cost": return "Special Cost -%d%%" % int(round(float(value) * 100.0))
		"guard_break": return "Guard Break %d%%" % int(round(float(value) * 100.0))
	return key.capitalize() + " +" + str(value)


func item_stat_lines(item: Dictionary) -> Array:
	var lines: Array = []
	if item.is_empty():
		return lines
	var stats: Dictionary = item.get("stats", {})
	var slot: String = str(item.get("slot", ""))
	# primary stats first, then others in a stable order
	var primary: Array = []
	if slot == "weapon":
		primary = ["damage", "attack_rate", "reach", "arc", "knock", "crit", "lifesteal", "hype_gain", "special_power", "special_cost", "guard_break"]
	else:
		primary = ["armor", "max_hp", "might", "grit", "focus", "damage_pct", "crit", "attack_speed", "move_speed", "lifesteal", "hype_gain", "hype_regen", "loot_luck", "xp_bonus", "special_power", "special_cost"]
	for k in primary:
		if stats.has(k) and float(stats[k]) != 0.0:
			# attribute point affixes are shown with a plus
			var is_affix := false
			for a in item.get("affixes", []):
				if a["id"] == k:
					is_affix = true
			var txt: String = stat_line(k, stats[k])
			if not is_affix and slot != "weapon" and k in ["armor", "max_hp", "might", "grit", "focus", "crit", "damage_pct", "attack_speed", "move_speed", "lifesteal", "hype_gain", "hype_regen", "loot_luck", "xp_bonus", "special_power", "special_cost"]:
				txt = txt.replace("+", "+")
			lines.append(txt)
	return lines


# ------------------------------------------------------------------ item comparisons
## A rough numeric power score used only for sorting / quick "better?" arrows in the UI.
func item_power(item: Dictionary) -> float:
	if item.is_empty():
		return 0.0
	var s: Dictionary = item.get("stats", {})
	var score := 0.0
	score += float(s.get("damage", 0)) * 2.2 * float(s.get("attack_rate", 1.0))
	score += float(s.get("max_hp", 0)) * 0.6
	score += float(s.get("armor", 0)) * 2.5
	score += float(s.get("might", 0)) * 9.0 + float(s.get("grit", 0)) * 8.0 + float(s.get("focus", 0)) * 7.0
	score += float(s.get("damage_pct", 0)) * 130.0
	score += float(s.get("crit", 0)) * 100.0
	score += float(s.get("attack_speed", 0)) * 100.0
	score += float(s.get("move_speed", 0)) * 40.0
	score += float(s.get("lifesteal", 0)) * 160.0
	score += float(s.get("hype_gain", 0)) * 50.0
	score += float(s.get("hype_regen", 0)) * 40.0
	score += float(s.get("special_power", 0)) * 80.0
	score += float(s.get("special_cost", 0)) * 70.0
	score += float(s.get("loot_luck", 0)) * 45.0 + float(s.get("xp_bonus", 0)) * 45.0
	score += float(s.get("reach", 0)) * 3.0 + float(s.get("knock", 0)) * 1.2
	return score

# ------------------------------------------------------------------ upgrades & display helpers
const MAX_UPGRADE := 5

func display_name(item: Dictionary) -> String:
	var n: String = str(item.get("name", "?"))
	var u: int = int(item.get("upg", 0))
	if u > 0:
		n += " +%d" % u
	return n


func upgrade_cost(item: Dictionary) -> int:
	if item.is_empty():
		return 0
	var u: int = int(item.get("upg", 0))
	if u >= MAX_UPGRADE:
		return 0
	var rm: float = float(rarity(str(item.get("rarity", "common"))).get("mult", 1.0))
	var base_cost: float = 22.0 + float(item.get("level", 1)) * 9.0 + item_power(item) * 0.28
	return int(round(base_cost * rm * (1.0 + float(u) * 0.8)))

func companion(id: String) -> Dictionary:
	for c in companions_list:
		if str(c.get("id", "")) == id:
			return c
	return {}
