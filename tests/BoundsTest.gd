extends "res://scripts/Main.gd"
## Regression test for the Room 1A wall cracks and the texture-warping fix.

func _ready() -> void:
	super._ready()
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _run() -> void:
	start_new_campaign()
	await _wait(0.5)
	Game.set_flag("intro_seen", true)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	start_battle("rm101", false)
	await _wait(1.2)
	var p = battle.player
	var params: Dictionary = battle.arena_info.get("params", {})
	var mat: ShaderMaterial = Assets.surface_mat("floor_linoleum", params)
	print("BOUNDS affine_param=", params.get("affine", -1.0), " shader_affine=", mat.get_shader_parameter("affine"), " snap=", params.get("snap_grid", -1.0), " shader_is_floor_linoleum=", mat != null)
	# Try to walk south through both seams at the ends of the hallway.
	for sx in [9.2, -9.2]:
		p.global_position = Vector3(sx, 0.05, -1.0)
		p.velocity = Vector3.ZERO
		await get_tree().physics_frame
		Input.action_press("move_forward")
		var min_z: float = p.global_position.z
		for i in range(110):
			await get_tree().physics_frame
			min_z = minf(min_z, p.global_position.z)
		Input.action_release("move_forward")
		await get_tree().physics_frame
		print("BOUNDS seam x=%.1f min_z=%.2f final_z=%.2f blocked=%s" % [sx, min_z, p.global_position.z, str(min_z > -1.62)])
	# Safety net: drop the player out of the world and confirm they are put back at spawn.
	p.global_position = Vector3(0, -5.0, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	print("BOUNDS fall_reset pos=", p.global_position, " near_spawn=", str(p.global_position.z > 9.0 and p.global_position.y >= 0.0))
	print("BOUNDS_DONE")
	get_tree().quit()
