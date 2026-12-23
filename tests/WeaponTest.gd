extends Node3D
## Close-up check of character rigs, weapon attachment and attack poses.

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.62, 0.82)
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var cam := Camera3D.new(); cam.fov = 48.0; cam.position = Vector3(0.0, 1.35, -5.2); add_child(cam); cam.look_at(Vector3(0, 1.05, 0))
	var fm := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 14); fm.mesh = pm; fm.material_override = Assets.surface_mat("floor_linoleum"); add_child(fm)
	var wall := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(14, 4, 0.3); wall.mesh = bm; wall.position = Vector3(0, 2, 2.0); wall.material_override = Assets.surface_mat("wall_plaster"); add_child(wall)

	var specs := [
		["player", -2.2, "meterstick", 0.0, "idle"],
		["hall_monitor", 0.0, "dodgeball", 0.0, "light"],
		["ally", 2.2, "broom", 0.0, "heavy"],
		["leader_principal", 4.2, "hallpass", 0.0, "idle"],
	]
	for sp in specs:
		var m := CharacterModel.new()
		m.setup(sp[0], 1.0, sp[2])
		m.position = Vector3(sp[1], 0, -1.0)
		add_child(m)
		if sp[4] == "light":
			m.play_attack(0, 1.6)
		elif sp[4] == "heavy":
			m.play_attack(3, 2.0)
		print("MODEL ", sp[0], " weapon_children=", m.weapon_mount.get_child_count(), " mount_pos=", m.weapon_mount.global_position if m.weapon_mount.is_inside_tree() else Vector3.ZERO)
	await get_tree().create_timer(0.95).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://screenshots/_weapon_test.png"))
	print("SAVED_WEAPON_TEST")
	get_tree().quit()
