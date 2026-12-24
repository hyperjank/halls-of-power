extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _run() -> void:
	var stage: String = OS.get_environment("HOP_STAGE")
	if stage == "":
		stage = "library"
	Game.new_game()
	_enter_campaign(false, stage)
	await _wait(0.4)
	start_battle(stage, true)
	var t0: int = Time.get_ticks_msec()
	var frames: int = 0
	for i in range(240):
		await get_tree().process_frame
		frames += 1
	var p = battle.player
	var fps: float = float(frames) * 1000.0 / maxf(1.0, float(Time.get_ticks_msec() - t0))
	print("STAGE_TEST id=", stage, " bounds=", battle.arena_bounds, " pos=", p.global_position, " state=", battle.state, " foes=", battle.enemies_alive(), " fps=", snappedf(fps, 0.1))
	if battle.war_mode:
		print("WAR_TEST bases=", battle.war_bases.size(), " owned=", battle.wave_index, " momentum=", snappedf(float(battle.war_momentum), 0.01), " gates=", battle.war_gates.size(), " frontline=", battle.war_frontline_name, " foes=", battle.enemies_alive())
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/stage_%s.png" % stage))
	get_tree().quit()
