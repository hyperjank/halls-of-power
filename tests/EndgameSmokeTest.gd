extends "res://scripts/Main.gd"
## Endgame autoplay smoke: all 12 After School route stages (3 lanes) + NG+ first battle.

var _results: Array = []
var _fail: int = 0
var _last_level: int = -1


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
	Game.save_game()


func _fight(tid: String, allow_retry: bool = true) -> bool:
	start_battle(tid, true)
	Game.set_flag("ending_seen", true)
	Engine.time_scale = 5.0
	var deadline: int = Time.get_ticks_msec() + 220000
	while not (current_overlay == "result" or screen == "ending") and Time.get_ticks_msec() < deadline:
		await _wait(0.5)
	Engine.time_scale = 1.0
	if current_overlay != "result":
		print("ENDGAME_ABORT ", tid, " overlay=", current_overlay, " screen=", screen)
		_fail += 1
		return false
	if _result_mode == "defeat":
		print("ENDGAME_DEFEAT ", tid)
		result_screen.retry_requested.emit()
		await _wait(0.8)
		if not allow_retry:
			_fail += 1
			return false
		return await _fight(tid, false)
	_last_level = battle.level if battle != null and is_instance_valid(battle) else -1
	_auto_gear()
	result_screen.continue_requested.emit()
	await _wait(0.9)
	if screen == "ending":
		ending_screen.keep_playing_requested.emit()
		await _wait(0.8)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		for g in range(1, 6):
			Game.set_flag("chapter_seen_%d" % g, true)
		strategy_screen._close_modal()
		await _wait(0.3)
	print("ENDGAME_WON ", tid, " lvl=", Game.level())
	return true


func _run() -> void:
	Game.new_game()
	Game.state["owned"] = ["rm101", "east_hall", "little_yard", "cafeteria", "art_room", "gym", "library", "computer_lab", "science_lab", "big_yard", "admin", "auditorium"]
	Game.state["money"] = 6000
	Game.gain_xp(22000.0)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	_auto_gear()
	var bought := 0
	while bought < 14 and Game.inventory().size() < 65:
		var res: Dictionary = Game.buy_mystery_item()
		if res.is_empty():
			break
		bought += 1
	_auto_gear()
	Game.set_flag("ending_seen", true)
	Game.mark_cutscene("ending")
	await _wait(0.5)
	_enter_campaign(false, "auditorium")
	await _wait(0.4)
	var lanes := [
		["WATCH", ["bus_loop", "corner_store", "rec_center", "public_library"]],
		["MAIN", ["skate_park", "laundromat", "arcade", "tunnel_walk"]],
		["HOME", ["pizza_plaza", "front_lawn", "city_hall", "block_party"]],
	]
	for lane in lanes:
		var rid: String = str(lane[0])
		var ok: bool = true
		for tid in lane[1]:
			var won: bool = await _fight(str(tid))
			if not won:
				ok = false
				break
		var complete: bool = Game.route_complete(rid)
		print("ENDGAME_ROUTE ", rid, " cleared=", complete, " progress=", Game.route_progress(rid), " ok=", ok)
		_results.append({"lane": rid, "cleared": complete, "progress": Game.route_progress(rid), "ok": ok})
		var sup: Dictionary = Game.buy_mystery_item() if Game.money() >= Game.mystery_locker_cost() and Game.inventory().size() < 70 else {}
		_auto_gear()
	# NG+ smoke
	var normal_before: int = int(Game.state.get("ranks", {}).size())
	Game.start_ng_plus()
	var ngp: int = int(Game.state.get("ng_plus", 0))
	var normal_saved: int = int(Game.state.get("normal_ranks", {}).size())
	var ng_ok: bool = await _fight("rm101")
	print("ENDGAME_NGPLUS cycle=", ngp, " normal_ranks_preserved=", normal_saved, " (before=", normal_before, ") battle_level=", _last_level, " won=", ng_ok, " owned=", Game.owned())
	var out := {"failures": _fail, "lanes": _results, "ng_plus": ngp, "normal_ranks": normal_saved, "ng_won": ng_ok}
	var f := FileAccess.open("res://screenshots/endgame_smoke.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(out, "\t"))
		f.close()
	print("ENDGAME_DONE failures=", _fail)
	get_tree().quit()
