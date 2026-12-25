class_name SettingsScreen
extends Control
## Settings: audio buses, shake/hitstop/camera, subtitles, save slot, gamepad remapping.

signal closed

var f_px: Font
var f_pxb: Font
var f_uib: Font
var _rows_left: Array = [
	["MASTER VOLUME", "master", 0.05, 0.0, 1.0],
	["MUSIC VOLUME", "music", 0.05, 0.0, 1.0],
	["SFX VOLUME", "sfx", 0.05, 0.0, 1.0],
	["VOICE VOLUME", "voice", 0.05, 0.0, 1.0],
	["SCREEN SHAKE", "shake_scale", 0.1, 0.0, 1.5],
	["HITSTOP", "hitstop_scale", 0.1, 0.0, 1.5],
	["CAMERA DISTANCE", "camera_scale", 0.05, 0.8, 1.25],
]
var _row_h: float = 21.0
var _y0: float = 44.0
var _sel: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	f_px = Assets.font("pixel")
	f_pxb = Assets.font("pixel_bold")
	f_uib = Assets.font("ui_bold")
	var b := UIKit.button("BACK  [ESC]", UIKit.TEAL, false, Vector2(120, 24), 10)
	b.position = Vector2(508, 328)
	b.pressed.connect(_close)
	b.focus_mode = Control.FOCUS_NONE
	add_child(b)
	focus_mode = Control.FOCUS_ALL
	grab_focus.call_deferred()


func _close() -> void:
	Settings.save_settings()
	Settings.apply()
	closed.emit()
	queue_free()


func _fmt_val(key: String, v) -> String:
	match key:
		"subtitles":
			return "ON" if bool(v) else "OFF"
		"save_slot":
			return "SLOT %d  %s" % [int(v), "SAVED" if Game.has_save() else "EMPTY"]
	return "%d%%" % int(round(float(v) * 100.0))


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.04, 0.075, 1.0))
	draw_rect(Rect2(0, 0, 640, 30), Color(0.05, 0.065, 0.12, 1.0))
	draw_rect(Rect2(0, 29, 640, 1), Color(0.95, 0.78, 0.36, 0.8))
	draw_string(f_uib, Vector2(12, 21), "SETTINGS", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.84, 0.35))
	draw_string(f_pxb, Vector2(112, 20), "D-PAD: SELECT  •  LEFT/RIGHT: ADJUST  •  A: TOGGLE  •  B/ESC: BACK", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.7, 0.78, 0.92))
	# left column
	var y: float = _y0
	for i in range(_rows_left.size()):
		var r: Array = _rows_left[i]
		var val = Settings.get(str(r[1]))
		_draw_row(16, y, 292, str(r[0]), _fmt_val(str(r[1]), val), float(val) / maxf(0.001, float(r[4])))
		y += _row_h
	# toggles
	for item in [["SUBTITLES", "subtitles", "ON" if Settings.subtitles else "OFF", 1.0 if Settings.subtitles else 0.0], ["SAVE SLOT", "save_slot", "SLOT %d  %s" % [Settings.save_slot, "SAVED" if Game.has_save() else "EMPTY"], (float(Settings.save_slot) - 1.0) / 2.0]]:
		_draw_row(16, y, 292, str(item[0]), str(item[2]), float(item[3]))
		y += _row_h
	# right column: controller remap
	draw_string(f_pxb, Vector2(328, 40), "CONTROLLER REMAP  (buttons + stick axes)", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.56, 0.92, 0.88))
	y = _y0 + 12.0
	for action in Settings.PAD_ACTIONS:
		var btn: int = int(Settings.pad.get(action, 0))
		_draw_row(324, y, 300, str(Settings.PAD_LABELS.get(action, action)), Settings.button_name(btn), -1.0)
		y += _row_h
	for ax_a in Settings.AXIS_ACTIONS:
		_draw_row(324, y, 300, "AXIS " + str(Settings.AXIS_LABELS.get(ax_a, ax_a)), Settings.axis_name(ax_a), -1.0)
		y += _row_h
	draw_rect(Rect2(0, 314, 640, 46), Color(0.045, 0.06, 0.1, 0.98))
	draw_rect(Rect2(0, 314, 640, 1), Color(0.3, 0.36, 0.5, 0.7))
	draw_string(f_px, Vector2(16, 332), "ACCESSIBILITY DEFAULTS: subtitles ON, shake 85%–100%, camera 100%, all buttons + stick axes remappable.", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.72, 0.78, 0.9))
	draw_string(f_px, Vector2(16, 346), "Audio buses: Master / Music / SFX / Voice. Save slots: 3 separate profiles + rotating .bak per slot.", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.72, 0.78, 0.9))

	# controller selection highlight
	var lcount: int = _rows_left.size() + 2
	var rx: float = 16.0
	var ry: float = _y0 + 0.0
	var rw: float = 292.0
	if _sel < lcount:
		ry = _y0 + float(_sel) * _row_h
	else:
		rx = 324.0
		ry = _y0 + 12.0 + float(_sel - lcount) * _row_h
		rw = 300.0
	draw_rect(Rect2(rx - 3, ry - 17, rw + 6, 25), Color(1.0, 0.9, 0.45, 0.95), false, 2.0)


func _draw_row(x: float, y: float, w: float, label: String, value: String, fill: float) -> void:
	draw_rect(Rect2(x, y - 14, w, 19), Color(0.07, 0.09, 0.15, 0.92), true)
	draw_rect(Rect2(x, y - 14, 3, 19), Color(0.95, 0.78, 0.36, 0.85), true)
	draw_string(f_pxb, Vector2(x + 10, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.92, 0.94, 0.99))
	if fill >= 0.0:
		var bx: float = x + w - 96.0
		draw_rect(Rect2(bx, y - 9, 58, 7), Color(0.14, 0.18, 0.26, 1.0), true)
		draw_rect(Rect2(bx, y - 9, 58.0 * clampf(fill, 0.0, 1.0), 7), Color(0.45, 0.86, 0.8, 1.0), true)
	draw_string(f_pxb, Vector2(x + w - 32, y), value, HORIZONTAL_ALIGNMENT_RIGHT, -1, 8, Color(1.0, 0.86, 0.45))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		var col: int = 0 if pos.x < 312 else 1
		var row: int = int(floor((pos.y - _y0 + 14.0) / _row_h))
		if col == 0:
			if row >= 0 and row < _rows_left.size() + 2:
				_sel = row
		else:
			if row >= 0 and row < Settings.PAD_ACTIONS.size():
				_sel = _rows_left.size() + 2 + row
			elif row >= Settings.PAD_ACTIONS.size() and row < Settings.PAD_ACTIONS.size() + Settings.AXIS_ACTIONS.size():
				_sel = _rows_left.size() + 2 + row
		if col == 0:
			if row < _rows_left.size():
				var r: Array = _rows_left[row]
				var step: float = float(r[2])
				var delta: float = -step if pos.x < 16.0 + 146.0 else step
				Settings.set(str(r[1]), clampf(float(Settings.get(str(r[1]))) + delta, float(r[3]), float(r[4])))
			elif row == _rows_left.size():
				Settings.subtitles = not Settings.subtitles
			elif row == _rows_left.size() + 1:
				Settings.save_slot = (int(Settings.save_slot) % 3) + 1
		else:
			if row >= 0 and row < Settings.PAD_ACTIONS.size():
				Settings.cycle_pad(str(Settings.PAD_ACTIONS[row]), 1)
			elif row >= Settings.PAD_ACTIONS.size() and row < Settings.PAD_ACTIONS.size() + Settings.AXIS_ACTIONS.size():
				Settings.cycle_axis(str(Settings.AXIS_ACTIONS[row - Settings.PAD_ACTIONS.size()]), 1)
		Settings.save_settings()
		Settings.apply()
		queue_redraw()
		get_viewport().set_input_as_handled()


func _pad_adjust(dir: int) -> void:
	var lcount: int = _rows_left.size() + 2
	if _sel < _rows_left.size():
		var r: Array = _rows_left[_sel]
		var step: float = float(r[2])
		Settings.set(str(r[1]), clampf(float(Settings.get(str(r[1]))) + step * float(dir), float(r[3]), float(r[4])))
	elif _sel == _rows_left.size():
		Settings.subtitles = not Settings.subtitles
	elif _sel == _rows_left.size() + 1:
		Settings.save_slot = ((int(Settings.save_slot) - 1 + dir + 3) % 3) + 1
	else:
		var ai: int = _sel - lcount
		if ai >= 0 and ai < Settings.PAD_ACTIONS.size():
			Settings.cycle_pad(str(Settings.PAD_ACTIONS[ai]), dir)
		elif ai >= Settings.PAD_ACTIONS.size() and ai < Settings.PAD_ACTIONS.size() + Settings.AXIS_ACTIONS.size():
			Settings.cycle_axis(str(Settings.AXIS_ACTIONS[ai - Settings.PAD_ACTIONS.size()]), dir)
	Settings.save_settings()
	Settings.apply()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
		return
	var total: int = _rows_left.size() + 2 + Settings.PAD_ACTIONS.size() + Settings.AXIS_ACTIONS.size()
	if event.is_action_pressed("ui_up"):
		_sel = wrapi(_sel - 1, 0, total)
		Audio.play_ui_hover()
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		_sel = wrapi(_sel + 1, 0, total)
		Audio.play_ui_hover()
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left"):
		_pad_adjust(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_pad_adjust(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_pad_adjust(1)
		get_viewport().set_input_as_handled()
