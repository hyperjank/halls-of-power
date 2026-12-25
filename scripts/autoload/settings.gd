extends Node
## Global player settings: audio buses, screen-shake/hitstop/camera, subtitles,
## save slot and gamepad button remapping. Persisted to user://hop_settings.json.

const PATH := "user://hop_settings.json"
const PAD_ACTIONS := ["attack", "heavy_attack", "special_attack", "jump", "dash", "heal", "interact", "heelys"]
const AXIS_ACTIONS := ["move_x", "move_y", "cam_x", "cam_y"]
const AXIS_LABELS := {"move_x": "MOVE X", "move_y": "MOVE Y", "cam_x": "CAMERA X", "cam_y": "CAMERA Y"}
const AXIS_NAMES := {0: "LS X", 1: "LS Y", 2: "RS X", 3: "RS Y", 4: "TRIG L", 5: "TRIG R"}
const PAD_LABELS := {"attack": "ATTACK", "heavy_attack": "HEAVY", "special_attack": "STORM", "jump": "JUMP", "dash": "DASH", "heal": "SNACK", "interact": "INTERACT", "heelys": "HEELYS"}
const BUTTONS := [0, 1, 2, 3, 4, 6, 7, 8, 9, 10, 11, 13, 14, 15]
const BUTTON_NAMES := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "BACK", 6: "START", 7: "L3", 8: "R3", 9: "LB", 10: "RB", 11: "D-UP", 13: "D-DOWN", 14: "D-LEFT", 15: "D-RIGHT"}

var master: float = 0.9
var music: float = 0.8
var sfx: float = 0.9
var voice: float = 1.0
var shake_scale: float = 1.0
var hitstop_scale: float = 1.0
var camera_scale: float = 1.0
var subtitles: bool = true
var save_slot: int = 1
var pad: Dictionary = {"attack": 10, "heavy_attack": 2, "special_attack": 3, "jump": 0, "dash": 1, "heal": 9, "interact": 10, "heelys": 7}
var axis_map: Dictionary = {
	"move_x": {"axis": 0, "inv": false}, "move_y": {"axis": 1, "inv": false},
	"cam_x": {"axis": 2, "inv": false}, "cam_y": {"axis": 3, "inv": false},
}


func _ready() -> void:
	load_settings()
	call_deferred("apply")


func load_settings() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (parsed is Dictionary):
		return
	for k in ["master", "music", "sfx", "voice", "shake_scale", "hitstop_scale", "camera_scale"]:
		if parsed.has(k):
			set(k, clampf(float(parsed[k]), 0.0, 1.5))
	if parsed.has("subtitles"):
		subtitles = bool(parsed["subtitles"])
	if parsed.has("save_slot"):
		save_slot = clampi(int(parsed["save_slot"]), 1, 3)
	if parsed.has("pad") and parsed["pad"] is Dictionary:
		for a in PAD_ACTIONS:
			if parsed["pad"].has(a):
				pad[a] = int(parsed["pad"][a])
	if parsed.has("axes") and parsed["axes"] is Dictionary:
		for a in AXIS_ACTIONS:
			if parsed["axes"].has(a) and parsed["axes"][a] is Dictionary:
				var ent: Dictionary = parsed["axes"][a]
				axis_map[a] = {"axis": clampi(int(ent.get("axis", 0)), 0, 5), "inv": bool(ent.get("inv", false))}


func save_settings() -> void:
	var d := {"master": master, "music": music, "sfx": sfx, "voice": voice, "shake_scale": shake_scale, "hitstop_scale": hitstop_scale, "camera_scale": camera_scale, "subtitles": subtitles, "save_slot": save_slot, "pad": pad, "axes": axis_map}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, "\t"))
		f.close()


func apply() -> void:
	apply_audio()
	apply_pad_bindings()


func apply_audio() -> void:
	if not Engine.has_singleton("AudioServer"):
		pass
	_set_bus("Master", master)
	for bn in [["Music", music], ["SFX", sfx], ["Voice", voice]]:
		var idx: int = AudioServer.get_bus_index(str(bn[0]))
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.0001, float(bn[1]))))


func _set_bus(bus_name: String, v: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.0001, v)))


func apply_pad_bindings() -> void:
	if not has_node("/root/Game"):
		return
	var g = get_node("/root/Game")
	for action in PAD_ACTIONS:
		if not InputMap.has_action(action):
			continue
		var evs: Array = InputMap.action_get_events(action)
		for e in evs:
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				InputMap.action_erase_event(action, e)
		if g.has_method("_bind_joy_button"):
			g._bind_joy_button(action, int(pad.get(action, 0)))
	# movement axes are read directly from axis_map (custom remappable sticks)
	for mv in ["move_left", "move_right", "move_forward", "move_back"]:
		if not InputMap.has_action(mv):
			continue
		for e in InputMap.action_get_events(mv):
			if e is InputEventJoypadMotion:
				InputMap.action_erase_event(mv, e)


func button_name(b: int) -> String:
	return str(BUTTON_NAMES.get(int(b), "BTN %d" % int(b)))


func axis_entry(action: String) -> Dictionary:
	if not axis_map.has(action):
		axis_map[action] = {"axis": 0, "inv": false}
	return axis_map[action]


func axis_name(action: String) -> String:
	var ent: Dictionary = axis_entry(action)
	var nm: String = str(AXIS_NAMES.get(int(ent.get("axis", 0)), "AXIS %d" % int(ent.get("axis", 0))))
	return ("-" if bool(ent.get("inv", false)) else "") + nm


func axis_label(action: String) -> String:
	return "%s  %s" % [str(AXIS_LABELS.get(action, action)), axis_name(action)]


func cycle_axis(action: String, dir: int = 1) -> void:
	var ent: Dictionary = axis_entry(action)
	var idx: int = int(ent.get("axis", 0)) * 2 + (1 if bool(ent.get("inv", false)) else 0)
	idx = wrapi(idx + dir, 0, 12)
	ent["axis"] = idx / 2
	ent["inv"] = (idx % 2) == 1
	axis_map[action] = ent
	apply_pad_bindings()


func _active_joy() -> int:
	for id in Input.get_connected_joypads():
		return int(id)
	return -1


func axis_value(action: String) -> float:
	var jid: int = _active_joy()
	if jid < 0:
		return 0.0
	var ent: Dictionary = axis_entry(action)
	var v: float = Input.get_joy_axis(jid, int(ent.get("axis", 0)))
	if bool(ent.get("inv", false)):
		v = -v
	return v


func move_vector() -> Vector2:
	var v := Vector2(axis_value("move_x"), axis_value("move_y"))
	var jid: int = _active_joy()
	if jid < 0:
		return Vector2.ZERO
	if v.length() > 1.0:
		v = v.normalized()
	return v


func cycle_pad(action: String, dir: int = 1) -> void:
	var cur: int = int(pad.get(action, 0))
	var i: int = BUTTONS.find(cur)
	if i < 0:
		i = 0
	i = (i + dir + BUTTONS.size()) % BUTTONS.size()
	pad[action] = int(BUTTONS[i])
	apply_pad_bindings()
	save_settings()
