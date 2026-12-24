extends "res://scripts/Main.gd"
## Regression: active-crew allies must actually spawn with their unique models, in the
## "allies" group with team "ally", so enemies/minimap/HUD see them in real battles.

func _ready() -> void:
	super._ready()
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _snap(shot: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/%s.png" % shot))
	print("CREWBATTLE_SHOT ", shot)


func _run() -> void:
	Game.new_game()
	for tid in ["little_yard", "gym", "art_room", "computer_lab", "big_yard"]:
		Game.capture_territory(tid)
	Game.state["crew_active"] = ["milo", "dex", "tank", "sunny", "wren"]
	Game.state["crew_gear"] = {}
	Game.emit_signal("stats_changed")
	print("CREWBATTLE stats allies=", Game.get_stats().get("allies"), " active=", Game.active_companions().size(), " expected_models=[ally_milo, ally_dex, ally_tank, ally_sunny, ally_wren]")
	start_battle("rm101", false)
	await _wait(4.0)
	var allies: Array = get_tree().get_nodes_in_group("allies")
	var got: Array = []
	var all_team_ok := true
	var all_group_ok := true
	for a in allies:
		if not is_instance_valid(a):
			continue
		got.append(str(a.model.model_name))
		if str(a.team) != "ally":
			all_team_ok = false
		if not a.is_in_group("allies"):
			all_group_ok = false
	got.sort()
	var expected: Array = ["ally_dex", "ally_milo", "ally_sunny", "ally_tank", "ally_wren"]
	expected.sort()
	print("CREWBATTLE spawned=", allies.size(), " models=", got, " models_ok=", got == expected, " team_ok=", all_team_ok, " group_ok=", all_group_ok)
	# enemy target selection must be able to choose an ally when the player is far
	var enemy = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.dead:
			enemy = e
			break
	var target_ok := false
	if enemy != null and allies.size() > 0:
		var a0 = allies[0]
		battle.player.global_position = Vector3(9.0, 0.02, 10.5)
		a0.global_position = enemy.global_position + Vector3(1.1, 0.02, 0.0)
		await get_tree().physics_frame
		enemy._pick_target()
		target_ok = enemy.target == a0
		print("CREWBATTLE enemy_target_is_ally=", target_ok, " target=", str(enemy.target.get("ally_name") if enemy.target != null else "none"), " enemy_at=", str(enemy.global_position.snapped(Vector3(0.1, 0.1, 0.1))), " ally_pos=", str(a0.global_position.snapped(Vector3(0.1, 0.1, 0.1))))
	# screenshot with the player back near the squad for visual proof
	battle.player.global_position = Vector3(0.0, 0.02, 9.0)
	for i in range(allies.size()):
		allies[i].global_position = Vector3(-2.4 + i * 1.2, 0.02, 8.0)
	battle.player.cam_yaw = 0.0
	battle.player.cam_pitch = 0.3
	await _wait(0.5)
	await _snap("crew_battle_lineup")
	print("CREWBATTLE_DONE")
	get_tree().quit()
