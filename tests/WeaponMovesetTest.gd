extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _run() -> void:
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
	var pl: Player = battle.player
	pl.autoplay = false
	pl.invuln_t = 999.0
	pl.stats["weapon_model"] = "meterstick"
	var cases := [
		["lunch_tray", "heavy", "QUAKE SLAM", "SEISMIC SLAM"],
		["broom", "long", "SWEEP LUNGE", "PIERCING LUNGE"],
		["spork", "fast", "FLURRY ENDER", "TWIN BLUR"],
		["dodgeball", "thrown", "RICOCHET TOSS", "BOMB TOSS"],
	]
	for c in cases:
		pl.stats["weapon_model"] = str(c[0])
		pl.ender_counts.clear()
		# animation class flag
		pl.model.play_attack(2, 0.3, pl._weapon_class())
		var anim_class: String = str(pl.model._attack_class)
		# light ender (3rd hit)
		pl.atk_state = Player.Atk.LIGHT
		pl.atk_style = 2
		pl.last_ender = ""
		var before_proj: int = get_tree().get_nodes_in_group("projectiles").size()
		pl._execute_melee_hit()
		var light_ender: String = pl.last_ender
		var proj_delta: int = get_tree().get_nodes_in_group("projectiles").size() - before_proj
		# heavy ender
		pl.atk_state = Player.Atk.HEAVY
		pl.last_ender = ""
		pl._execute_melee_hit()
		var heavy_ender: String = pl.last_ender
		var ok: bool = anim_class == str(c[1]) and light_ender == str(c[2]) and heavy_ender == str(c[3])
		if str(c[1]) == "thrown" and proj_delta <= 0:
			ok = false
		print("WEAPON_MOVESET ", c[1], " model=", c[0], " anim=", anim_class, " light_ender=", light_ender, " heavy_ender=", heavy_ender, " projectiles+=", proj_delta, " ok=", ok)
	await _wait(0.4)
	print("WEAPON_MOVESET_DONE")
	get_tree().quit()
