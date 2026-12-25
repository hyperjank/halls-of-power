class_name CutscenePortrait
extends Control
## In-engine 3D character bust portrait for cutscenes: styled backdrop + framed
## SubViewport render of the speaker's actual kit model, with subtle idle motion.

var vp: SubViewport
var vc: SubViewportContainer
var world: Node3D
var cam: Camera3D
var model: CharacterModel
var speaker: String = ""
var bg_col: Color = Color(0.2, 0.24, 0.38)
var _t: float = 0.0
var _font: Font

const COMPANION_MODELS := {
	"MILO": "ally_milo", "PRISCILLA": "ally_priscilla", "DEX": "ally_dex",
	"TANK": "ally_tank", "SUNNY": "ally_sunny", "WREN": "ally_wren",
}
const SPEAKER_COLORS := {
	"PRINCIPAL POWERS": Color(0.34, 0.28, 0.48), "MILO": Color(0.86, 0.54, 0.2),
	"PRISCILLA": Color(0.28, 0.46, 0.72), "DEX": Color(0.34, 0.56, 0.36),
	"TANK": Color(0.64, 0.3, 0.26), "SUNNY": Color(0.84, 0.68, 0.2),
	"WREN": Color(0.32, 0.6, 0.62), "THE BOOKWORM": Color(0.3, 0.34, 0.62),
	"ADMIN ADMIN": Color(0.52, 0.32, 0.36), "LUNCH LADY HILDA": Color(0.62, 0.44, 0.16),
	"NEIGHBORHOOD WATCH CAPTAIN": Color(0.24, 0.42, 0.36), "FOOD TRUCK BARON": Color(0.68, 0.32, 0.18),
	"ARCADE CHAMP": Color(0.34, 0.2, 0.56), "HOA PRESIDENT": Color(0.5, 0.28, 0.32),
}
static var _leader_models: Dictionary = {}


static func _models() -> Dictionary:
	if _leader_models.is_empty() and FileAccess.file_exists("res://data/enemies.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))
		if parsed is Dictionary and parsed.has("leaders"):
			for k in parsed["leaders"].keys():
				var ent: Dictionary = parsed["leaders"][k]
				_leader_models[str(ent.get("name", k)).to_upper()] = str(ent.get("model", "player"))
	return _leader_models


static func model_for(speaker_name: String) -> String:
	var sp: String = speaker_name.to_upper()
	if COMPANION_MODELS.has(sp):
		return str(COMPANION_MODELS[sp])
	var m: Dictionary = _models()
	if m.has(sp):
		return str(m[sp])
	# short-name fallback (e.g. "HALL SWEEP CAPTAIN")
	for k in m.keys():
		if str(k).find(sp) != -1 or sp.find(str(k)) != -1:
			return str(m[k])
	return "player"


static func color_for(speaker_name: String) -> Color:
	var sp: String = speaker_name.to_upper()
	if SPEAKER_COLORS.has(sp):
		return SPEAKER_COLORS[sp]
	var pal: Array = [Color(0.34, 0.42, 0.6), Color(0.58, 0.34, 0.3), Color(0.28, 0.52, 0.44), Color(0.54, 0.38, 0.58), Color(0.6, 0.5, 0.24)]
	return pal[absi(sp.hash()) % pal.size()]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = Assets.font("pixel_bold")
	vc = SubViewportContainer.new()
	vc.stretch = true
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vc.position = Vector2(14, 10)
	vc.size = size - Vector2(28, 20)
	add_child(vc)
	vp = SubViewport.new()
	vp.size = Vector2i(maxi(64, int(size.x - 28)), maxi(64, int(size.y - 20)))
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vc.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.84, 0.8)
	env.ambient_light_energy = 0.75
	we.environment = env
	world.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.94, 0.82)
	key.light_energy = 1.35
	key.rotation = Vector3(-0.55, 0.55, 0.0)
	world.add_child(key)
	var rim := OmniLight3D.new()
	rim.light_color = Color(1.0, 0.78, 0.45)
	rim.light_energy = 1.6
	rim.omni_range = 4.5
	rim.position = Vector3(-1.4, 2.1, -1.2)
	world.add_child(rim)
	cam = Camera3D.new()
	cam.fov = 33.0
	cam.near = 0.1
	cam.far = 20.0
	world.add_child(cam)
	cam.position = Vector3(0.48, 1.56, 1.95)
	cam.look_at(Vector3(0.0, 1.36, 0.0), Vector3.UP)
	cam.current = true


func set_speaker(speaker_name: String) -> void:
	speaker = speaker_name
	bg_col = color_for(speaker_name)
	if model != null and is_instance_valid(model):
		model.queue_free()
	model = CharacterModel.new()
	model.setup(model_for(speaker_name), 1.0, "")
	world.add_child(model)
	model.position = Vector3(0.0, -0.12, 0.0)
	model.rotation.y = PI + 0.14
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if cam != null and is_instance_valid(cam):
		cam.position.x = 0.48 + sin(_t * 0.7) * 0.055
		cam.position.y = 1.56 + sin(_t * 0.9 + 0.7) * 0.018
		cam.look_at(Vector3(0.0, 1.36, 0.0), Vector3.UP)
	if model != null and is_instance_valid(model):
		model.rotation.y = PI + 0.14 + sin(_t * 0.55) * 0.045


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var base: Color = bg_col
	# dark-to-accent vertical wash
	for i in range(12):
		var k: float = float(i) / 11.0
		draw_rect(Rect2(0, k * h, w, h / 11.0 + 1.0), base.darkened(0.62 - 0.42 * k))
	# stage floor band
	draw_rect(Rect2(0, h * 0.76, w, h * 0.24), base.darkened(0.5))
	draw_rect(Rect2(0, h * 0.76, w, 2), Color(1.0, 0.86, 0.52, 0.55))
	# diagonal spotlight beams
	for i in range(4):
		var x0: float = w * (0.08 + i * 0.24) + sin(_t * 0.35 + i) * 10.0
		var beam := PackedVector2Array([Vector2(x0 - 26, 0), Vector2(x0 + 26, 0), Vector2(x0 + 88, h), Vector2(x0 + 18, h)])
		draw_colored_polygon(beam, Color(1.0, 0.92, 0.72, 0.065 + 0.02 * (i % 2)))
	# retro scanlines
	for y in range(0, int(h), 4):
		draw_rect(Rect2(0, y, w, 1), Color(0, 0, 0, 0.10))
	# corner brackets + double frame
	draw_rect(Rect2(0.5, 0.5, w - 1, h - 1), Color(1.0, 0.84, 0.36, 0.95), false, 2.0)
	draw_rect(Rect2(4.5, 4.5, w - 9, h - 9), Color(0.04, 0.05, 0.09, 0.55), false, 1.0)
	for cx2 in [[0.0, 0.0, 1.0, 1.0], [w, 0.0, -1.0, 1.0], [0.0, h, 1.0, -1.0], [w, h, -1.0, -1.0]]:
		draw_line(Vector2(cx2[0], cx2[1]), Vector2(cx2[0] + 22 * cx2[2], cx2[1]), Color(1.0, 0.86, 0.42), 3.0)
		draw_line(Vector2(cx2[0], cx2[1]), Vector2(cx2[0], cx2[1] + 22 * cx2[3]), Color(1.0, 0.86, 0.42), 3.0)
	# file tag
	if _font != null:
		draw_string(_font, Vector2(12, 19), "PINECREST FIELD FILE // %s" % speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(1.0, 0.92, 0.65, 0.9))
