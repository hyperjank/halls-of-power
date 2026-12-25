extends "res://scripts/Main.gd"

var _row: Array = []

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _auto_gear() -> void:
	for slot in Game.EQUIP_SLOTS:
		var cur: Dictionary = Game.get_equipped(slot)
		var best: Dictionary = cur
		for it in Game.inventory():
			if str(it.get("slot", "")) != slot:
				continue
			if best.is_empty() or GameData.item_power(it) > GameData.item_power(best):
				best = it
		if not best.is_empty() and str(best.get("id", "")) != str(cur.get("id", "")):
			Game.equip(str(best.get("id", "")))
	var pattern := ["might", "might", "grit", "might", "grit", "focus", "might", "grit", "might", "speed"]
	var idx := 0
	while Game.attr_points() > 0 and idx < 800:
		Game.allocate_attr(pattern[idx % pattern.size()])
		idx += 1

func _fight(tid: String) -> void:
	start_battle(tid, true)
	var wc: int = battle.wave_count
	var mini: String = ""
	if battle.waves.size() >= 5:
		mini = str(battle.waves[3].get("leader", ""))
	Engine.time_scale = 5.0
	var tap: int = Time.get_ticks_msec()
	var deadline: int = tap + 260000
	var max_wave: int = 0
	var saw_midboss: bool = false
	while not (current_overlay == "result" or screen == "ending") and Time.get_ticks_msec() < deadline:
		if battle != null and is_instance_valid(battle):
			max_wave = maxi(max_wave, battle.wave_index)
			var ln = battle.get("leader_node")
			if is_instance_valid(ln) and not ln.dead and str(ln.get("leader_id")) == mini:
				saw_midboss = true
		await _wait(0.25)
	Engine.time_scale = 1.0
	var secs: float = float(Time.get_ticks_msec() - tap) / 1000.0
	var mode: String = _result_mode if current_overlay == "result" else "timeout"
	print("LENGTH ", tid, " waves=", wc, " midboss=", mini, " saw_midboss=", saw_midboss, " result=", mode, " wall=", snappedf(secs, 0.1), " game~=", snappedf(secs * 5.0, 0.1), " max_wave=", max_wave)
	_row.append({"tid": tid, "waves": wc, "midboss": mini, "saw_midboss": saw_midboss, "result": mode, "wall": secs})
	if current_overlay != "result":
		return
	if mode == "defeat":
		result_screen.retry_requested.emit()
		await _wait(0.8)
		return
	result_screen.continue_requested.emit()
	await _wait(0.8)
	if screen == "ending":
		ending_screen.keep_playing_requested.emit()
		await _wait(0.6)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
		await _wait(0.2)
	_auto_gear()

func _run() -> void:
	Game.new_game()
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	Game.set_flag("ending_seen", true)
	Game.mark_cutscene("ending")
	_auto_gear()
	await _wait(0.4)
	# 1) TRUE level-1 run with starter gear
	print("POWER pre-fight rm101 lvl=", Game.level(), " hp=", Game.get_stats().get("max_hp"), " inv=", Game.inventory().size())
	await _fight("rm101")
	# 2) mid/late-game loadout like real campaign progress
	Game.state["owned"] = ["rm101", "east_hall", "little_yard", "cafeteria", "art_room", "gym", "library", "computer_lab", "science_lab", "big_yard", "admin"]
	Game.gain_money(5000)
	Game.gain_xp(26000.0)
	_auto_gear()
	var bought := 0
	while bought < 16 and Game.inventory().size() < 65:
		var res: Dictionary = Game.buy_mystery_item()
		if res.is_empty():
			break
		bought += 1
	_auto_gear()
	await _wait(0.3)
	print("POWER before lvl=", Game.level(), " hp=", Game.get_stats().get("max_hp"), " inv=", Game.inventory().size(), " money=", Game.money())
	for tid in ["gym", "arcade"]:
		print("POWER pre-fight ", tid, " lvl=", Game.level(), " hp=", Game.get_stats().get("max_hp"))
		await _fight(tid)
	print("LENGTH_DONE")
	get_tree().quit()
