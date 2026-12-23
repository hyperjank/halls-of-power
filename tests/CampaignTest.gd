extends "res://scripts/Main.gd"
## Full-campaign autoplay harness. Clears every territory in level order using the
## autopilot, auto-equips upgrades, spends attribute points, opens Mystery Lockers,
## logs stalls/defeats and walks through chapter cards and the ending.
## Run: godot --path . res://tests/CampaignTest.tscn

var _rng := RandomNumberGenerator.new()
var _stall_reported := {}


func _ready() -> void:
	_rng.seed = 12345
	super._ready()
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _snap(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://screenshots/%s.png" % shot_name))
	print("CAMPAIGN_SHOT ", shot_name)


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
			print("  EQUIP ", slot, " -> ", best.get("name", "?"), " [", best.get("rarity", "?"), "]")
	# spend attribute points: 45% might, 30% grit, 15% focus, 10% speed
	var pattern := ["might", "might", "grit", "might", "grit", "focus", "might", "grit", "might", "speed"]
	var idx := 0
	while Game.attr_points() > 0 and idx < 500:
		Game.allocate_attr(pattern[idx % pattern.size()])
		idx += 1
	Game.save_game()


func _log_enemy_state(tag: String) -> void:
	if battle == null or not is_instance_valid(battle):
		return
	var parts: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		parts.append("%s@(%.1f,%.1f) st=%s tgt=%s d=%.1f" % [str(e.arch), e.global_position.x, e.global_position.z, str(e.state), str(e.target != null and e.target.team), e.global_position.distance_to(battle.player.global_position)])
	print(tag, " player=", battle.player.global_position, " hp=", battle.player.hp, " atk=", battle.player.atk_state, " enemies=", parts)


func _run() -> void:
	_rng.randomize()
	start_new_campaign()
	await _wait(0.8)
	Game.set_flag("intro_seen", true)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	await _wait(0.2)
	_auto_gear()
	var battle_no := 0
	var defeats := 0
	var total_real_ms := Time.get_ticks_msec()
	while not Game.campaign_complete() and battle_no < 16:
		battle_no += 1
		var tid: String = Game.next_recommended()
		if tid == "":
			print("CAMPAIGN_NO_TARGET owned=", Game.owned())
			break
		var tc: Dictionary = GameData.territory(tid)
		print("CAMPAIGN_BATTLE %d %s (%s, lvl %d) %s" % [battle_no, tid, str(tc.get("name", "")), int(tc.get("level", 1)), Game.debug_summary()])
		start_battle(tid, true)
		Engine.time_scale = 2.0
		var battle_start_ms := Time.get_ticks_msec()
		var deadline_ms := battle_start_ms + 330000
		var last_kills := -1
		var last_kill_ms := battle_start_ms
		var next_report_ms := battle_start_ms + 12000
		_stall_reported.clear()
		while not (current_overlay == "result" or screen == "ending") and Time.get_ticks_msec() < deadline_ms:
			await _wait(1.2)
			if battle != null and is_instance_valid(battle):
				var st: Dictionary = battle.get_quick_status()
				var now: int = Time.get_ticks_msec()
				if int(st.kills) != last_kills:
					last_kills = int(st.kills)
					last_kill_ms = now
				if now >= next_report_ms:
					next_report_ms = now + 12000
					print("  t=%.0f wave %s/%s kills=%s foes=%s hp=%.0f lvl=%d" % [float(st.time), str(st.wave), str(st.waves), str(st.kills), str(st.enemies), float(st.hp), Game.level()])
				if now - last_kill_ms > 18000 and not _stall_reported.has("x") and battle.state == "fighting":
					_stall_reported["x"] = true
					print("  STALL_DETECTED for ", str(tid))
					_log_enemy_state("  STALL")
		Engine.time_scale = 1.0
		if current_overlay != "result":
			print("CAMPAIGN_FAIL timeout/unknown on ", tid, " overlay=", current_overlay, " screen=", screen)
			_log_enemy_state("  FAIL_STATE")
			await _snap("campaign_timeout_%s.png" % tid)
			break
		if _result_mode == "defeat":
			defeats += 1
			print("CAMPAIGN_DEFEAT on ", tid, " kills=", battle.kills if battle != null else -1, " time=%.1f" % (float(Time.get_ticks_msec() - battle_start_ms) / 1000.0))
			await _snap("campaign_defeat_%s" % tid)
			result_screen.retry_requested.emit()
			await _wait(1.0)
			if defeats >= 4:
				print("CAMPAIGN_FAIL three defeats")
				break
			battle_no -= 1
			continue
		# victory -> collect summary from result state is gone; print via Game state
		_auto_gear()
		print("CAMPAIGN_WON %s in %.0fs  %s  owned=%s" % [tid, float(Time.get_ticks_msec() - battle_start_ms) / 1000.0, Game.debug_summary(), str(Game.owned())])
		result_screen.continue_requested.emit()
		await _wait(1.0)
		if screen == "ending":
			await _wait(0.8)
			await _snap("campaign_ending")
			print("CAMPAIGN_ENDING shown; owned=", Game.owned_count(), "/", Game.total_territories(), " ", Game.debug_summary())
			ending_screen.keep_playing_requested.emit()
			await _wait(0.8)
		if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
			for g in range(1, 5):
				Game.set_flag("chapter_seen_%d" % g, true)
			strategy_screen._close_modal()
			await _wait(0.4)
		# spend money on Mystery Lockers (and equip the results) while rich
		var lockers := 0
		while Game.money() >= Game.mystery_locker_cost() and lockers < 2 and Game.inventory().size() < 70:
			var res: Dictionary = Game.buy_mystery_item()
			if res.is_empty():
				break
			lockers += 1
			var it: Dictionary = res.get("item", {})
			print("  LOCKER -> ", it.get("name", "?"), " [", it.get("rarity", "?"), "]")
		_auto_gear()
		Game.save_game()
		await _wait(0.3)
	print("CAMPAIGN_DONE battles=%d defeats=%d real=%.0fs complete=%s %s" % [battle_no, defeats, float(Time.get_ticks_msec() - total_real_ms) / 1000.0, str(Game.campaign_complete()), Game.debug_summary()])
	await _snap("campaign_final_map")
	get_tree().quit()
