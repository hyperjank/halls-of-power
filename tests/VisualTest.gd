extends Node3D
## Visual smoke test for character kit, props, PSX shader and environment.

var frames := 0

func _ready() -> void:
	# environment
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = load("res://assets/textures/sky.png")
	sky.sky_material = pano
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.86, 0.93)
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 2.7, 8.0)
	cam.fov = 55.0
	add_child(cam)
	cam.look_at(Vector3(0.0, 1.1, 0.0))

	# floor + wall strips
	var fm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 24)
	fm.mesh = pm
	fm.material_override = Assets.surface_mat("floor_linoleum")
	add_child(fm)
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(16, 4, 0.3)
	wall.mesh = bm
	wall.position = Vector3(0, 2, -4.2)
	wall.material_override = Assets.surface_mat("wall_plaster")
	add_child(wall)

	# characters
	var chars := [["player", 0.0, 2.0, "meterstick"], ["hall_monitor", -2.0, 2.0, "ruler"], ["bully", -4.0, 2.0, "dodgeball"],
		["dodgeballer", 2.0, 2.0, "spork"], ["leader_hall", 4.0, 2.0, "meterstick"], ["leader_principal", 0.0, 3.0, "hallpass"]]
	for c in chars:
		var m := CharacterModel.new()
		m.setup(c[0], 1.15, c[3])
		m.position = Vector3(c[1], 0, c[2] - 4.0)
		m.rotation.y = PI
		add_child(m)

	# props
	var prop_specs := [["desk", Vector3(-5, 0, 1.2), 0.0], ["desk", Vector3(-3.6, 0, 1.2), 0.0], ["teacher_desk", Vector3(5, 0, 0.6), -0.4],
		["locker_bank", Vector3(5.2, 0, -4.0), 0.0], ["locker_bank", Vector3(6.5, 0, -4.0), 0.0], ["vending_machine", Vector3(2.8, 0, -2.0), 0.3],
		["bookshelf", Vector3(-6.5, 0, -3.9), 0.0], ["trophy_case", Vector3(0.0, 0, -4.0), 0.0]]
	for p in prop_specs:
		var n := Assets.spawn_prop(p[0])
		n.position = p[1]
		n.rotation.y = p[2]
		add_child(n)
	print("VISUAL_TEST_READY")


func _process(_delta: float) -> void:
	frames += 1
	if frames == 12:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := ProjectSettings.globalize_path("res://screenshots/_visual_test.png")
		img.save_png(path)
		print("SAVED_SCREENSHOT ", path, " ", img.get_width(), "x", img.get_height())
		get_tree().quit()
