class_name MedalGallery
extends Control
## Full-screen Medal Gallery: every territory's best rank, best time and challenge records.

signal closed

var f_px: Font
var f_pxb: Font
var f_uib: Font
var _t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	f_px = Assets.font("pixel")
	f_pxb = Assets.font("pixel_bold")
	f_uib = Assets.font("ui_bold")
	var b := UIKit.button("BACK  [ESC]", UIKit.TEAL, false, Vector2(120, 24), 10)
	b.position = Vector2(508, 326)
	b.pressed.connect(_close)
	add_child(b)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _fmt_time(sec: float) -> String:
	if sec <= 0.0:
		return "--:--"
	var s: int = int(sec)
	return "%d:%02d" % [s / 60, s % 60]


func _rank_color(r: String) -> Color:
	if r == "S":
		return Color(1.0, 0.84, 0.3)
	if r == "A":
		return Color(0.56, 0.86, 1.0)
	if r == "B":
		return Color(0.62, 0.9, 0.66)
	if r == "C":
		return Color(0.76, 0.78, 0.84)
	return Color(0.4, 0.44, 0.54)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.04, 0.075, 1.0))
	draw_rect(Rect2(0, 0, 640, 30), Color(0.05, 0.065, 0.12, 1.0))
	draw_rect(Rect2(0, 29, 640, 1), Color(0.95, 0.78, 0.36, 0.8))
	draw_string(f_uib, Vector2(12, 21), "MEDAL GALLERY", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.84, 0.35))
	draw_string(f_pxb, Vector2(206, 20), "BEST RANK / BEST TIME PER TERRITORY", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.72, 0.8, 0.94))
	var ranks: Dictionary = Game.state.get("ranks", {})
	var order: Array = GameData.territory_order
	var normal_done: int = 0
	var s_count: int = 0
	var challenge_count: int = 0
	for i in range(order.size()):
		var tid: String = str(order[i])
		var t: Dictionary = GameData.territory(tid)
		var col: int = i / 12
		var row: int = i % 12
		var x: float = 16.0 + col * 314.0
		var y: float = 46.0 + row * 22.0
		var owned: bool = Game.is_owned(tid)
		var rk: String = str(ranks.get(tid, ""))
		if rk != "":
			normal_done += 1
		if rk == "S":
			s_count += 1
		var bg: Color = Color(0.07, 0.09, 0.15, 0.9) if (row % 2 == 0) else Color(0.06, 0.08, 0.13, 0.9)
		draw_rect(Rect2(x, y - 13, 300, 20), bg, true)
		draw_rect(Rect2(x, y - 13, 3, 20), _rank_color(rk) if rk != "" else Color(0.25, 0.3, 0.42), true)
		var nm: String = str(t.get("name", tid)).to_upper()
		if nm.length() > 22:
			nm = nm.substr(0, 21) + "."
		draw_string(f_pxb, Vector2(x + 10, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.94, 0.94, 0.88) if owned else Color(0.56, 0.62, 0.74))
		# rank badge
		draw_circle(Vector2(x + 214, y - 4), 8.2, Color(0.03, 0.04, 0.08))
		draw_circle(Vector2(x + 214, y - 4), 7.0, _rank_color(rk))
		draw_string(f_pxb, Vector2(x + 208, y - 0.5), rk if rk != "" else "-", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.06, 0.06, 0.08))
		draw_string(f_px, Vector2(x + 230, y), _fmt_time(Game.best_time(tid)), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.82, 0.88, 0.96))
	for k in ranks.keys():
		if ":" in str(k) or "@" in str(k):
			challenge_count += 1
	draw_rect(Rect2(0, 316, 640, 44), Color(0.045, 0.06, 0.1, 0.98))
	draw_rect(Rect2(0, 316, 640, 1), Color(0.3, 0.36, 0.5, 0.7))
	draw_string(f_pxb, Vector2(16, 334), "MEDALS %d/%d   //   S-RANKS %d   //   CHALLENGE RECORDS %d   //   NG+ CYCLE %d" % [normal_done, order.size(), s_count, challenge_count, int(Game.state.get("ng_plus", 0))], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.86, 0.9, 1.0))
	draw_string(f_px, Vector2(16, 348), "S: <15% DMG / 75s   A: <35% / 130s   B: <70%   C: CLEAR   //   CHALLENGES: NO SNACKS / HEELYS ONLY / SWORDLESS", HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(0.66, 0.72, 0.86))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	closed.emit()
	queue_free()
