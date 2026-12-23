extends "res://scripts/Main.gd"
## End-to-end vertical-slice flow test: New Campaign -> intro -> autoplay battle ->
## victory result overlay -> campaign map with captured territory -> save check.

func _ready() -> void:
	super._ready()
	call_deferred("_run_flow")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _snap(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://screenshots/flow_%s.png" % shot_name))
	print("FLOW_SHOT ", shot_name)


func _run_flow() -> void:
	start_new_campaign()
	await _wait(0.9)
	await _snap("01_intro")
	print("FLOW intro_modal=", strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer), " screen=", screen)
	Game.set_flag("intro_seen", true)
	strategy_screen._close_modal()
	start_battle("rm101", true)
	await _wait(9.0)
	await _snap("02_battle")
	var t0: int = Time.get_ticks_msec()
	while not (current_overlay == "result" and _result_mode == "victory") and Time.get_ticks_msec() - t0 < 160000:
		await _wait(1.5)
		if battle != null and is_instance_valid(battle):
			print("FLOW status ", str(battle.get_quick_status()), " lvl=", Game.level(), " hp=%.0f" % battle.player.hp, " allies=", get_tree().get_nodes_in_group("allies").size())
	await _wait(0.7)
	await _snap("03_result")
	print("FLOW victory overlay=", current_overlay, " mode=", _result_mode, " owned=", str(Game.owned()), " lvl=", Game.level(), " inv=", Game.inventory().size(), " money=", Game.money(), " time=", Time.get_ticks_msec() - t0)
	if current_overlay == "result":
		result_screen.continue_requested.emit()
	await _wait(1.0)
	await _snap("04_map_after")
	print("FLOW after_continue screen=", screen, " overlay=", current_overlay, " selected=", strategy_screen.selected, " owned=", str(Game.owned()))
	print("FLOW save_exists=", Game.has_save(), " summary=", str(Game.peek_save_summary()))
	# round-trip load check
	var lvl_before: int = Game.level()
	var owned_before: int = Game.owned_count()
	var loaded: bool = Game.load_game()
	print("FLOW load_ok=", loaded, " lvl_match=", Game.level() == lvl_before, " owned_match=", Game.owned_count() == owned_before, " inv=", Game.inventory().size())
	get_tree().quit()
