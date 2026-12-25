extends Node3D
## Quick visual QA: builds all 12 tactical arenas in turn and saves a screenshot of each.

const LAYOUTS := ["classroom_wing", "hallway", "playground", "cafeteria", "art_room", "gym", "library", "computer_lab",
	"science_lab", "admin", "schoolyard", "auditorium", "campus_showdown"]
const CAMS := {
	"classroom_wing": [Vector3(12.0, 36.0, 27.0), Vector3(12.0, 0.0, 2.0)],
	"hallway": [Vector3(14.0, 46.0, 29.0), Vector3(14.0, 0.0, 1.0)],
	"playground": [Vector3(3.0, 54.0, 34.0), Vector3(3.0, 0.0, 0.0)],
	"cafeteria": [Vector3(0, 32.0, 21.0), Vector3(0, 0.0, 0.0)],
	"art_room": [Vector3(14.0, 44.0, 31.0), Vector3(14.0, 0.0, 1.0)],
	"gym": [Vector3(0, 38.0, 22.0), Vector3(0, 0.0, 0.0)],
	"library": [Vector3(0, 34.0, 21.0), Vector3(0, 0.0, 0.0)],
	"computer_lab": [Vector3(14.5, 44.0, 30.0), Vector3(14.5, 0.0, 1.5)],
	"science_lab": [Vector3(15.0, 44.0, 30.0), Vector3(15.0, 0.0, 1.5)],
	"admin": [Vector3(14.5, 44.0, 30.0), Vector3(14.5, 0.0, 1.4)],
	"schoolyard": [Vector3(6.4, 58.0, 38.0), Vector3(6.4, 0.0, 4.0)],
	"auditorium": [Vector3(0, 4.4, 11.0), Vector3(0, 1.8, -6.0)],
	"campus_showdown": [Vector3(0, 86.0, 40.0), Vector3(0, 0.0, -1.0)],
}
var only := ""
var cam: Camera3D
var env: Environment
var we: WorldEnvironment


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.split("=", true, 1)[1]
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = Assets.tex("sky")
	sky.sky_material = pano
	env.sky = sky
	env.ambient_light_color = Color(0.86, 0.84, 0.78)
	env.ambient_light_energy = 0.5
	we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.far = 200.0
	cam.current = true
	add_child(cam)
	call_deferred("_run")


func _run() -> void:
	var list: Array = [only] if only != "" else LAYOUTS
	for lid in list:
		print("TOUR ", lid)
		var holder := Node3D.new()
		add_child(holder)
		var info: Dictionary = ArenaBuilder.build(holder, str(lid))
		if str(lid) in ["classroom_wing", "hallway", "art_room", "computer_lab", "science_lab", "admin", "cafeteria", "gym", "library", "campus_showdown"]:
			for ch in holder.find_children("*", "", true, false):
				var nm: String = str(ch.name).to_lower()
				if nm.contains("ceil") or nm.contains("roof"):
					ch.visible = false
		var p = info.get("player_spawn", Vector3.ZERO)
		var m := CharacterModel.new()
		m.setup("player", 1.0, "meterstick")
		m.position = p + Vector3(0, 0.02, 0)
		m.rotation.y = PI
		holder.add_child(m)
		var c = CAMS.get(str(lid), [Vector3(0, 4, 10), Vector3.ZERO])
		cam.position = c[0]
		cam.look_at(c[1])
		for i in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://screenshots/arena_%s.png" % str(lid)))
		print("TOUR_SAVED ", lid)
		if str(lid) == "campus_showdown":
			# cutaway: hide roof shells and pull the camera up for a whole-campus overview
			for ch in holder.find_children("Geo_ceiling", "", true, false):
				ch.visible = false
			cam.position = Vector3(0, 96.0, 22.0)
			cam.look_at(Vector3(0, 0.0, -1.0))
			for i in range(3):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img2 := get_viewport().get_texture().get_image()
			img2.save_png(ProjectSettings.globalize_path("res://screenshots/arena_campus_showdown_top.png"))
			print("TOUR_SAVED campus_showdown_top")
		holder.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().quit()
