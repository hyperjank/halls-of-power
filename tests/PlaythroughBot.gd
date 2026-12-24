extends "res://scripts/Main.gd"
## Full-campaign bot playthrough that grabs a screenshot every 10 s wall-clock.

var _shots: Array = []
var _capture_done: bool = false
var _bot_dir: String = "res://screenshots/playthrough"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_bot_dir))
	super._ready()
	call_deferred("_run_bot")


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
	while Game.attr_points() > 0 and idx < 500:
		Game.allocate_attr(pattern[idx % pattern.size()])
		idx += 1
	Game.save_game()


func _capture_loop() -> void:
	while not _capture_done:
		await get_tree().create_timer(10.0, true, false, true).timeout
		if _capture_done:
			break
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var idx: int = _shots.size() + 1
		var fname: String = "%s/shot_%03d.png" % [_bot_dir, idx]
		img.save_png(ProjectSettings.globalize_path(fname))
		var st: String = screen
		var ov: String = current_overlay
		var bt: String = ""
		if battle != null and is_instance_valid(battle):
			bt = "%s:%s:wave%s:%dfoes" % [str(battle.territory_id), str(battle.state), str(battle.wave_index), battle.enemies_alive()]
		var rec := {"idx": idx, "t": snappedf(float(Time.get_ticks_msec()) / 1000.0, 0.1), "file": fname, "screen": st, "overlay": ov, "battle": bt}
		_shots.append(rec)
		print("BOT_SHOT ", JSON.stringify(rec))


func _run_bot() -> void:
	_capture_loop()
	start_new_campaign()
	await _wait(0.8)
	Game.set_flag("intro_seen", true)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	await _wait(0.2)
	Game.mark_cutscene("ending")
	_auto_gear()
	await _wait(4.0)
	var battle_no := 0
	var defeats := 0
	while not Game.campaign_complete() and battle_no < 16:
		battle_no += 1
		var tid: String = Game.next_recommended()
		if tid == "":
			break
		start_battle(tid, true)
		Engine.time_scale = 4.0
		var deadline_ms: int = Time.get_ticks_msec() + 240000
		while not (current_overlay == "result" or screen == "ending") and Time.get_ticks_msec() < deadline_ms:
			await _wait(0.5)
		Engine.time_scale = 1.0
		if current_overlay != "result":
			print("BOT_ABORT timeout on ", tid, " overlay=", current_overlay, " screen=", screen)
			break
		if _result_mode == "defeat":
			defeats += 1
			print("BOT_DEFEAT ", tid)
			result_screen.retry_requested.emit()
			await _wait(1.0)
			if defeats >= 4:
				break
			battle_no -= 1
			continue
		print("BOT_WON ", tid)
		_auto_gear()
		result_screen.continue_requested.emit()
		await _wait(1.0)
		if screen == "ending":
			await _wait(1.2)
			ending_screen.keep_playing_requested.emit()
			await _wait(0.8)
		if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
			for g in range(1, 6):
				Game.set_flag("chapter_seen_%d" % g, true)
			strategy_screen._close_modal()
			await _wait(0.4)
		var lockers := 0
		while Game.money() >= Game.mystery_locker_cost() and lockers < 2 and Game.inventory().size() < 70:
			var res: Dictionary = Game.buy_mystery_item()
			if res.is_empty():
				break
			lockers += 1
		_auto_gear()
		Game.save_game()
		await _wait(0.3)
	print("BOT_DONE battles=", battle_no, " defeats=", defeats, " complete=", Game.campaign_complete(), " shots=", _shots.size())
	await _wait(6.0)
	_capture_done = true
	await _wait(0.5)
	var f := FileAccess.open("res://screenshots/playthrough/manifest.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"complete": Game.campaign_complete(), "battles": battle_no, "defeats": defeats, "shots": _shots}, "\t"))
		f.close()
	get_tree().quit()
