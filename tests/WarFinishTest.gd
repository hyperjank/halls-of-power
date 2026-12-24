extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _run() -> void:
	Game.new_game()
	Game.state["owned"] = ["rm101", "east_hall", "little_yard", "cafeteria", "art_room", "gym", "library", "computer_lab", "science_lab", "big_yard", "admin"]
	Game.gain_xp(6000.0)
	while Game.attr_points() > 0:
		Game.allocate_attr("might")
	_enter_campaign(false, "auditorium")
	await _wait(0.4)
	start_battle("auditorium", true)
	var t0: int = Time.get_ticks_msec()
	var last_b: int = -1
	while Time.get_ticks_msec() - t0 < 120000 and screen == "battle":
		await _wait(10.0)
		if battle != null and is_instance_valid(battle):
			var cs: int = 0
			var progs: Array = []
			for capb in battle.war_bases:
				if is_instance_valid(capb.get("captain_node")) and not capb.captain_node.dead:
					cs += 1
				progs.append("%s:%s:%.2f" % [str(capb.name).substr(0,4), str(capb.owner).substr(0,1), float(capb.capture_prog)])
			print("WARFIN t=%.0f bases=%d/6 foes=%d allies=%d hp=%.0f kills=%d caps_alive=%d state=%s pos=(%.0f,%.0f) progs=%s" % [(Time.get_ticks_msec() - t0) / 1000.0, battle.wave_index, battle.enemies_alive(), get_tree().get_nodes_in_group("allies").size(), battle.player.hp, battle.kills, cs, battle.state, battle.player.global_position.x, battle.player.global_position.z, str(progs)])
	print("WARFIN end overlay=", current_overlay, " screen=", screen, " t=", (Time.get_ticks_msec() - t0) / 1000.0)
	get_tree().quit()
