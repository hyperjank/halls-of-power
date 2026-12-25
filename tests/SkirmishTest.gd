extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _run() -> void:
	Game.new_game()
	start_new_campaign()
	await _wait(0.5)
	Game.set_flag("intro_seen", true)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	await _wait(0.2)
	start_battle("rm101", true)
	Engine.time_scale = 4.0
	# wait for fighting state
	var dl: int = Time.get_ticks_msec() + 15000
	while (battle == null or battle.state != "fighting") and Time.get_ticks_msec() < dl:
		await _wait(0.2)
	print("SKIRM_SETUP points=", battle.skirmish_points.size(), " labels=", [battle.skirmish_points[0].label, battle.skirmish_points[1].label] if battle.skirmish_points.size() >= 2 else [])
	var mid: Vector3 = (battle.skirmish_points[0].pos + battle.skirmish_points[1].pos) * 0.5
	var dl2: int = Time.get_ticks_msec() + 20000
	while (str(battle.skirmish_points[0].owner) != "player" or str(battle.skirmish_points[1].owner) != "player" or float(battle.skirmish_momentum) < 0.45) and Time.get_ticks_msec() < dl2:
		if battle.player != null and is_instance_valid(battle.player):
			battle.player.global_position = Vector3(mid.x, 0.04, mid.z)
			battle.player.velocity = Vector3.ZERO
		await _wait(0.2)
	var tvals: Array = []
	for pt in battle.skirmish_points:
		tvals.append(snappedf(float(pt.t), 0.01))
		print("SKIRMISH_POINT ", pt.label, " owner=", pt.owner, " t=", tvals[-1], " momentum=", snappedf(battle.skirmish_momentum, 0.01), " control=", snappedf(battle.control_pct, 0.01))
	var hp0: float = battle.player.hp
	battle.player.hp = maxf(1.0, hp0 - 30.0)
	var hp_low: float = battle.player.hp
	var dl3: int = Time.get_ticks_msec() + 3500
	while Time.get_ticks_msec() < dl3:
		if battle.player != null and is_instance_valid(battle.player):
			battle.player.global_position = Vector3(mid.x, 0.04, mid.z)
			battle.player.velocity = Vector3.ZERO
		await _wait(0.2)
	print("SKIRMISH_PUSH momentum=", snappedf(battle.skirmish_momentum, 0.01), " control=", snappedf(battle.control_pct, 0.01), " hp_gain=", snappedf(battle.player.hp - hp_low, 0.1))
	Engine.time_scale = 1.0
	print("SKIRMISH_DONE points=", tvals)
	get_tree().quit()
