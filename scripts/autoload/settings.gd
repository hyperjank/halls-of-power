extends Node
## Global player settings: audio buses, screen-shake/hitstop/camera, subtitles,
## save slot and gamepad button remapping. Persisted to user://hop_settings.json.

const PATH := "user://hop_settings.json"
const PAD_ACTIONS := ["attack", "heavy_attack", "special_attack", "jump", "dash", "heal", "interact", "heelys"]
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


func save_settings() -> void:
	var d := {"master": master, "music": music, "sfx": sfx, "voice": voice, "shake_scale": shake_scale, "hitstop_scale": hitstop_scale, "camera_scale": camera_scale, "subtitles": subtitles, "save_slot": save_slot, "pad": pad}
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


func button_name(b: int) -> String:
	return str(BUTTON_NAMES.get(int(b), "BTN %d" % int(b)))


func cycle_pad(action: String, dir: int = 1) -> void:
	var cur: int = int(pad.get(action, 0))
	var i: int = BUTTONS.find(cur)
	if i < 0:
		i = 0
	i = (i + dir + BUTTONS.size()) % BUTTONS.size()
	pad[action] = int(BUTTONS[i])
	apply_pad_bindings()
	save_settings()
