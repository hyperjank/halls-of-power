class_name CutsceneScreen
extends Control
## JSON-driven PS1-style cutscene player: speaker still, dialogue box, voice, subtitles.
## Advance with Enter/Space/A or click; Esc skips the scene.

signal closed

var scene_id: String = ""
var pages: Array = []
var idx: int = 0
var bg: ColorRect
var still: ColorRect
var initials_lbl: Label
var portrait: CutscenePortrait
var speaker_lbl: Label
var text_lbl: Label
var hint_lbl: Label
var accent: Color = Color(1.0, 0.82, 0.36)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size = Vector2(640, 360)
	z_index = 200
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	bg = ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.08, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	still = ColorRect.new()
	still.color = Color(0.08, 0.1, 0.18, 1.0)
	still.position = Vector2(120, 36)
	still.size = Vector2(400, 190)
	still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(still)
	portrait = CutscenePortrait.new()
	portrait.position = Vector2(96, 20)
	portrait.size = Vector2(448, 208)
	add_child(portrait)
	still.visible = false
	var box := ColorRect.new()
	box.color = Color(0.05, 0.06, 0.12, 0.96)
	box.position = Vector2(20, 240)
	box.size = Vector2(600, 104)
	add_child(box)
	var border := ColorRect.new()
	border.color = Color(0.95, 0.78, 0.36, 0.85)
	border.position = Vector2(20, 240)
	border.size = Vector2(600, 2)
	add_child(border)
	speaker_lbl = UIKit.label("", 10, Color(1.0, 0.84, 0.42), "pixel_bold")
	speaker_lbl.position = Vector2(32, 248)
	add_child(speaker_lbl)
	text_lbl = UIKit.label_wrapped("", 9, Color(0.94, 0.95, 1.0), "ui", 560)
	text_lbl.position = Vector2(32, 270)
	text_lbl.size = Vector2(574, 56)
	add_child(text_lbl)
	hint_lbl = UIKit.label("", 7, Color(0.72, 0.78, 0.9), "pixel")
	hint_lbl.position = Vector2(360, 326)
	hint_lbl.size = Vector2(248, 14)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(hint_lbl)


static func scene_keys() -> Dictionary:
	var out: Dictionary = {}
	if FileAccess.file_exists("res://data/cutscenes.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/cutscenes.json"))
		if parsed is Dictionary:
			out = parsed
	return out


static func pick_for_territory(tid: String) -> String:
	var all: Dictionary = scene_keys()
	var t: Dictionary = GameData.territory(tid)
	var lid: String = str(t.get("leader", ""))
	var bkey: String = "boss_" + lid
	if all.has(bkey):
		return bkey
	var grade: int = int(t.get("grade", 1))
	var ckey: String = "chapter_%d" % grade
	if grade >= 2 and all.has(ckey):
		return ckey
	return ""


func setup(id: String) -> void:
	scene_id = id
	var all: Dictionary = scene_keys()
	pages = all.get(id, [])
	idx = 0
	if pages.is_empty():
		closed.emit()
		queue_free()
		return
	_show_page()


func _show_page() -> void:
	var pg: Dictionary = pages[idx]
	var sp: String = str(pg.get("speaker", ""))
	speaker_lbl.text = sp
	text_lbl.text = str(pg.get("text", ""))
	if has_node("/root/Settings"):
		text_lbl.visible = bool(Settings.subtitles)
	if portrait != null and is_instance_valid(portrait):
		portrait.set_speaker(sp)
	accent = CutscenePortrait.color_for(sp)
	hint_lbl.text = "%d / %d   ENTER / SPACE / A: NEXT   ESC: SKIP" % [idx + 1, pages.size()]
	var v: String = str(pg.get("voice", ""))
	if v != "" and Audio.has_method("has_voice") and Audio.has_voice(v):
		Audio.voice(v)
	Audio.sfx("ui_click", 0.8, -6.0)


func advance() -> void:
	idx += 1
	if idx >= pages.size():
		closed.emit()
		queue_free()
	else:
		_show_page()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		var leave: bool = event.is_action_pressed("ui_cancel")
		get_viewport().set_input_as_handled()
		if leave:
			closed.emit()
			queue_free()
		else:
			advance()
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
		get_viewport().set_input_as_handled()
		if event.keycode == KEY_ESCAPE:
			closed.emit()
			queue_free()
		else:
			advance()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		advance()
