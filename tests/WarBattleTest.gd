extends "res://scripts/Main.gd"
## Whole-school war smoke/visual test: base capture, crowd scale, ragdolls.

func _ready() -> void:
	super._ready()
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _snap(shot: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/%s.png" % shot))
	print("WAR_SHOT ", shot)


func _run() -> void:
	Game.new_game()
	for tid in GameData.territory_order:
		if str(tid) != "auditorium":
			Game.capture_territory(str(tid))
	var prof: Dictionary = Game.profile()
	prof["level"] = 16
	prof["attr_points"] = 30
	for a in ["might", "might", "grit", "might", "grit", "focus", "might", "grit", "speed", "speed"]:
		Game.allocate_attr(a)
	for cid in ["dex", "tank", "sunny", "milo", "wren"]:
		Game.set_companion_active(cid, true)
	_enter_campaign(false, "auditorium")
	await _wait(0.5)
	start_battle("auditorium", true)
	await _wait(9.0)
	if battle != null and is_instance_valid(battle):
		print("WAR_BEGIN mode=", battle.war_mode, " state=", battle.state, " bases=", battle.war_bases.size(), " foes=", battle.enemies_alive())
	await _snap("war_battle_01")
	Engine.time_scale = 2.0
	var t0: int = Time.get_ticks_msec()
	for i in range(5):
		await _wait(4.0)
		if battle != null and is_instance_valid(battle):
			var st: Dictionary = battle.get_quick_status()
			var pb: int = 0
			for b in battle.war_bases:
				if str(b.owner) == "player":
					pb += 1
			print("WAR t=%.0f fps=%d state=%s foes=%d kills=%d bases=%d/%d hp=%.0f control=%.2f" % [float(Time.get_ticks_msec() - t0) / 1000.0, Engine.get_frames_per_second(), str(battle.state), int(battle.enemies_alive()), int(battle.kills), pb, battle.war_bases.size(), float(st.hp), float(battle.control_pct)])
		await _snap("war_battle_%02d" % (i + 2))
	Engine.time_scale = 1.0
	print("WAR_DONE state=", battle.state if battle != null and is_instance_valid(battle) else "gone", " overlay=", current_overlay)
	get_tree().quit()
