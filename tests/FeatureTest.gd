extends "res://scripts/Main.gd"
## Inventory/economy/crew feature test: long item detail scrolling, EQUIP BEST, SELL JUNK,
## TRAIN upgrade, crew roster/activation/gifting, and per-companion perks.

func _ready() -> void:
	super._ready()
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _snap(shot: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/%s.png" % shot))
	print("FEATURE_SHOT ", shot)


func _run() -> void:
	start_new_campaign()
	await _wait(0.6)
	Game.set_flag("intro_seen", true)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	# unlock every companion via story progression, give the tester spending money
	for tid in ["little_yard", "gym", "art_room", "computer_lab"]:
		Game.capture_territory(tid)
	Game.gain_money(900)
	# --- regression: TRAIN must keep small float stats (hype_regen etc.) as floats
	var probe := {"id": "probe_floats", "slot": "charm", "name": "Fraction Probe", "rarity": "common", "level": 1, "value": 10, "stats": {
		"hype_regen": 0.05, "lifesteal": 0.02, "crit": 0.02, "guard_break": 0.05, "attack_rate": 0.8, "reach": 2.5,
		"knock": 3.2, "move_speed": 0.1, "damage_pct": 0.04, "attack_speed": 0.05, "special_power": 0.08,
		"special_cost": 0.05, "loot_luck": 0.03, "xp_bonus": 0.03, "damage": 10}}
	Game.add_item(probe, false)
	var probe_ok: bool = Game.upgrade_item("probe_floats")
	var ps: Dictionary = Game.get_item("probe_floats").get("stats", {})
	var probe_float_ok := true
	for fk in ["hype_regen", "lifesteal", "crit", "guard_break", "attack_rate", "reach", "knock", "move_speed", "damage_pct", "attack_speed", "special_power", "special_cost", "loot_luck", "xp_bonus"]:
		if float(ps.get(fk, 0.0)) > 0.009:
			pass
		elif float(ps.get(fk, 0.0)) <= 0.0:
			probe_float_ok = false
	# guard_break/special_cost etc. are all well above zero; hype_regen was the one rounded to 0 before
	print("FEATURE upgrade_floats ok=", probe_ok, " hype_regen=", ps.get("hype_regen", 0.0), " lifesteal=", ps.get("lifesteal", 0.0), " guard_break=", ps.get("guard_break", 0.0), " all_positive=", probe_float_ok)
	Game.sell_item("probe_floats")
	# one big flashy weapon with a long name + four extra spares to sell
	var strong: Dictionary = GameData.roll_item(9, {"base_id": "hallpass", "slot": "weapon", "rarity": "legendary"})
	if strong.is_empty():
		strong = GameData.roll_item(9, {"slot": "weapon", "rarity": "legendary"})
	strong["name"] = "After-School Legendary Golden Hall Pass of Absolutely Unreasonable Authority"
	Game.add_item(strong, false)
	for i in range(4):
		var spare: Dictionary = GameData.roll_item(9, {"slot": "charm", "rarity": "rare"})
		if not spare.is_empty():
			Game.add_item(spare, false)
	var inv0: int = Game.inventory().size()
	var money0: int = Game.money()
	print("FEATURE start inv=", inv0, " money=", money0, " weapon=", Game.get_equipped("weapon").get("name", "?"))

	# --- inventory: long item detail must scroll instead of pushing buttons off screen
	open_inventory()
	await _wait(0.5)
	inventory_ui._selected_id = str(strong.get("id", ""))
	inventory_ui.refresh()
	await _wait(0.3)
	await _snap("ui_inventory_long")
	print("FEATURE long_detail selected=", inventory_ui._selected_id == str(strong.get("id", "")), " money=", Game.money())

	# --- EQUIP BEST
	var eq_res: Dictionary = Game.equip_best()
	await _wait(0.2)
	print("FEATURE equip_best changed=", eq_res.get("changed", 0), " detail=", str(eq_res.get("detail", [])))
	print("FEATURE equipped weapon=", Game.get_equipped("weapon").get("name", "?"), " is_strong=", Game.is_equipped(str(strong.get("id", ""))))

	# --- SELL JUNK
	var inv_before_junk: int = Game.inventory().size()
	var money_before_junk: int = Game.money()
	var junk_res: Dictionary = Game.sell_junk()
	await _wait(0.2)
	print("FEATURE sell_junk count=", junk_res.get("count", 0), " earned=", junk_res.get("money", 0), " inv ", inv_before_junk, "->", Game.inventory().size(), " money ", money_before_junk, "->", Game.money())
	inventory_ui.refresh()
	await _wait(0.2)
	await _snap("ui_inventory_after_junk")

	# --- comparison against a very long equipped name (far-right detail must wrap)
	var compare_spare: Dictionary = GameData.roll_item(8, {"base_id": "ruler", "slot": "weapon", "rarity": "rare"})
	compare_spare["name"] = "Reinforced After-School Supplemental Regulation Meterstick of the Student Council"
	Game.add_item(compare_spare, false)
	inventory_ui._selected_id = str(compare_spare.get("id", ""))
	inventory_ui.refresh()
	await _wait(0.3)
	await _snap("ui_inventory_compare_long")
	print("FEATURE compare_long selected_spare=", inventory_ui._selected_id == str(compare_spare.get("id", "")))

	# --- TRAIN upgrade
	var wid: String = str(Game.get_equipped("weapon").get("id", ""))
	var p0: float = GameData.item_power(Game.get_item(wid))
	var cost: int = GameData.upgrade_cost(Game.get_item(wid))
	var money_pre: int = Game.money()
	var up_ok: bool = Game.upgrade_item(wid)
	await _wait(0.2)
	inventory_ui._selected_id = wid
	inventory_ui.refresh()
	await _wait(0.3)
	await _snap("ui_inventory_trained")
	print("FEATURE train ok=", up_ok, " upg=", int(Game.get_item(wid).get("upg", 0)), " power ", snappedf(p0, 0.1), "->", snappedf(GameData.item_power(Game.get_item(wid)), 0.1), " cost=", cost, " money ", money_pre, "->", Game.money())
	close_inventory()
	await _wait(0.3)

	# --- CREW
	open_crew()
	await _wait(0.5)
	await _snap("ui_crew")
	var before_stats: Dictionary = Game.get_stats()
	print("FEATURE crew initial active=", Game.active_companions().size(), " stats allies=", before_stats.get("allies", 0))
	for cid in ["dex", "tank", "sunny", "wren"]:
		var ok: bool = Game.set_companion_active(cid, true)
		print("FEATURE crew activate ", cid, " -> ", ok, " active=", Game.active_companions().size())
	Game.save_game()
	# spare trinkets so there is something to gift (they won't be upgrades over equipped gear)
	for i in range(2):
		var gift_spare: Dictionary = GameData.roll_item(4, {"base_id": "eraser", "slot": "charm", "rarity": "rare"})
		if not gift_spare.is_empty():
			Game.add_item(gift_spare, false)
	crew_ui.refresh()
	await _wait(0.2)
	var g1: Dictionary = Game.auto_gift_best("milo")
	var g2: Dictionary = Game.auto_gift_best("priscilla")
	Game.save_game()
	crew_ui._selected_id = "milo"
	crew_ui.refresh()
	await _wait(0.4)
	await _snap("ui_crew_geared")
	var st: Dictionary = Game.get_stats()
	var bon: Dictionary = Game.get_bonuses()
	print("FEATURE crew gift1=", str(g1.get("item", {}).get("name", "-")), " gift2=", str(g2.get("item", {}).get("name", "-")))
	print("FEATURE crew active=", Game.active_companions().size(), " perks xp=", snappedf(float(bon.get("xp_bonus", 0.0)), 0.01), " damage=", snappedf(float(bon.get("damage_pct", 0.0)), 0.01), " max_hp_bonus=", snappedf(float(bon.get("max_hp", 0.0)), 0.1), " crit=", snappedf(float(bon.get("crit", 0.0)), 0.001), " hype=", snappedf(float(bon.get("hype_gain", 0.0)), 0.01), " luck=", snappedf(float(bon.get("loot_luck", 0.0)), 0.01), " all 6=", Game.active_companions().size() == 5)
	print("FEATURE stats max_hp=", st.get("max_hp"), " dmg=", st.get("weapon_damage"), " allies=", st.get("allies"))
	close_crew()
	await _wait(0.3)
	# --- C hotkey opens/closes the crew overlay from the map
	_key(KEY_C)
	await _wait(0.3)
	print("FEATURE crew hotkey open overlay='", current_overlay, "' visible=", crew_ui.visible)
	_key(KEY_C)
	await _wait(0.3)
	print("FEATURE crew hotkey close overlay='", current_overlay, "' visible=", crew_ui.visible)
	# --- Mystery Locker popup must wrap a very long legendary name
	strategy_screen._show_item_popup(strong, {"upgrade": true, "power": 400.0, "old_power": 100.0})
	await _wait(0.5)
	await _snap("ui_locker_long")
	print("FEATURE locker_popup modal=", strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer))
	strategy_screen._close_modal()
	await _wait(0.2)
	print("FEATURE save=", Game.save_game(), " inv=", Game.inventory().size(), " money=", Game.money())
	print("FEATURE_DONE")
	get_tree().quit()


func _key(code: int) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
