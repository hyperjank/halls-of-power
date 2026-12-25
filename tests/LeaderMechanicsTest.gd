extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _run() -> void:
	var mids: Array = ["hall_enforcer", "sub_driver", "recess_warden", "lunch_sub", "club_treasurer", "detention_proctor", "faculty_sentinel", "night_guard", "rival_arcade", "hoa_inspector"]
	var unique_set: Dictionary = {}
	for mid in mids:
		var lead: Dictionary = GameData.leaders.get(str(mid), {})
		var ab: Array = lead.get("abilities", [])
		var u: String = str(ab[0]) if ab.size() > 0 else ""
		print("LEADER_MECH ", mid, " name=", lead.get("name", "?"), " unique=", u)
		unique_set[u] = true
	Game.new_game()
	start_new_campaign()
	await _wait(0.4)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	start_battle("rm101", true)
	await _wait(1.2)
	battle.set_physics_process(false)
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.queue_free()
	await _wait(0.2)
	battle.player.autoplay = false
	battle.player.invuln_t = 999.0
	var executed: Dictionary = {}
	for mid in mids:
		battle.player.hp = battle.player.max_hp
		var scaled: Dictionary = GameData.leader_scaled(str(mid), 4)
		var ln: Enemy = battle._spawn_enemy(scaled, battle.player.global_position + Vector3(2.5, 0, 0), 0.0)
		ln.target = battle.player
		ln._start_ability()
		ln.ability_target_pos = battle.player.global_position
		ln._execute_ability()
		var uniq: String = str(ln.abilities[0])
		var casted: bool = ln.ability_casts.has(uniq)
		executed[uniq] = casted
		print("LEADER_CAST ", mid, " ability=", uniq, " casted=", casted, " state=", ln.state)
		ln.queue_free()
		await _wait(0.25)
	print("LEADER_MECHANICS_DONE unique=", unique_set.size(), " executed=", executed.size())
	get_tree().quit()
