extends "res://scripts/Main.gd"
## Camera/wall-clip diagnostic: periodic screenshots + player/camera positions in an autoplay battle.

func _ready() -> void:
	super._ready()
	call_deferred("_run")


func _run() -> void:
	start_new_campaign()
	await get_tree().create_timer(0.5, true, false, true).timeout
	Game.set_flag("intro_seen", true)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	start_battle("rm101", true)
	Engine.time_scale = 1.0
	for i in range(14):
		await get_tree().create_timer(1.0, true, false, true).timeout
		if battle == null or not is_instance_valid(battle) or battle.player == null:
			break
		var p = battle.player
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://screenshots/camdebug_%02d.png" % i))
		print("CAMDEBUG t=%d p=%s cam=%s yaw=%.2f pitch=%.2f arm_len=%.2f state=%s atk=%s" % [i, str(p.global_position.snapped(Vector3(0.01, 0.01, 0.01))), str(p.cam.global_position.snapped(Vector3(0.01, 0.01, 0.01))), p.cam_yaw, p.cam_pitch, p.cam_arm.get_hit_length(), str(battle.state), str(p.atk_state)])
	get_tree().quit()
