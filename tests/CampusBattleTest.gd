extends "res://scripts/Main.gd"
## Targeted autoplay test for the whole-school finale layout (auditorium territory -> campus_showdown).

func _ready() -> void:
	super._ready()
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _snap(shot: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/%s.png" % shot))
	print("CAMPUS_BATTLE_SHOT ", shot)


func _run() -> void:
	Game.new_game()
	for tid in GameData.territory_order:
		if str(tid) != "auditorium":
			Game.capture_territory(str(tid))
	# strong level-16 build so the finale test measures the layout, not level 1 gear
	var prof: Dictionary = Game.profile()
	prof["level"] = 16
	prof["attr_points"] = 40
	for a in ["might", "might", "grit", "might", "grit", "focus", "might", "grit", "might", "speed"]:
		Game.allocate_attr(a)
	for slot in ["weapon", "outfit", "shoes", "charm"]:
		for i in range(2):
			var it: Dictionary = GameData.roll_item(16, {"slot": slot, "rarity": "legendary"})
			if not it.is_empty():
				Game.add_item(it, false)
	Game.equip_best()
	for cid in ["dex", "tank", "sunny"]:
		Game.set_companion_active(cid, true)
	Game.gain_money(500)
	print("CAMPUS_BATTLE setup lvl=", Game.level(), " hp=", Game.get_stats().get("max_hp"), " dmg=", Game.get_stats().get("weapon_damage"), " crew=", Game.active_companions().size(), " active_territory=", Game.next_recommended())
	_enter_campaign(false, "auditorium")
	await _wait(0.5)
	start_battle("auditorium", true)
	Engine.time_scale = 2.0
	await _wait(4.0)
	await _snap("campus_battle_01")
	var t0: int = Time.get_ticks_msec()
	var shot_n := 1
	var last_shot := 0
	while current_overlay != "result" and Time.get_ticks_msec() - t0 < 190000:
		await _wait(2.0)
		if battle != null and is_instance_valid(battle):
			var st: Dictionary = battle.get_quick_status()
			var t_real: float = float(Time.get_ticks_msec() - t0) / 1000.0
			if int(st.kills) != last_shot:
				last_shot = int(st.kills)
			if int(t_real) % 12 < 2 and shot_n < 6:
				shot_n += 1
				await _snap("campus_battle_%02d" % shot_n)
			if int(t_real) % 6 < 2:
				print("CAMPUS_BATTLE t=%.0f wave %s/%s kills=%s foes=%s hp=%.0f pos=%s" % [float(st.time), str(st.wave), str(st.waves), str(st.kills), str(st.enemies), float(st.hp), str(battle.player.global_position.snapped(Vector3(0.1, 0.1, 0.1)))])
	Engine.time_scale = 1.0
	await _wait(0.5)
	await _snap("campus_battle_result")
	print("CAMPUS_BATTLE_DONE overlay=", current_overlay, " mode=", _result_mode, " real=%.0fs" % (float(Time.get_ticks_msec() - t0) / 1000.0))
	if battle != null and is_instance_valid(battle):
		print("CAMPUS_BATTLE stats kills=", battle.kills, " state=", battle.state, " time=%.1f" % battle.elapsed)
	get_tree().quit()
