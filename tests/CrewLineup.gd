extends Node3D
## Renders every named companion side by side for model-diversity verification.

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.26, 0.36)
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(14, 8)
	floor_m.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.32, 0.42, 0.36)
	floor_m.material_override = fm
	add_child(floor_m)
	var ids := ["milo", "priscilla", "dex", "tank", "sunny", "wren"]
	for i in range(ids.size()):
		var c: Dictionary = GameData.companion(str(ids[i]))
		var m := CharacterModel.new()
		m.setup(str(c.get("model", "ally")), 1.0, ["ruler", "spork", "dodgeball", "broom", "meterstick", "plunger"][i])
		m.position = Vector3(-3.4 + i * 1.36, 0.02, 0.0)
		add_child(m)
		var lbl := Label3D.new()
		lbl.text = str(c.get("name", "?")).split(" ")[0] + "\n" + str(c.get("role", ""))
		lbl.font_size = 42
		lbl.pixel_size = 0.0032
		lbl.position = Vector3(-3.4 + i * 1.36, 2.18, 0.0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(1, 0.95, 0.8)
		lbl.outline_size = 10
		add_child(lbl)
	var cam := Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.position = Vector3(0, 1.75, 7.4)
	cam.look_at(Vector3(0, 1.15, 0.0))
	cam.current = true
	await get_tree().create_timer(0.8, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/ui_crew_lineup.png"))
	print("LINEUP_SAVED")
	get_tree().quit()
