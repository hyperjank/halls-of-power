class_name StrategyScreen
extends Control
## Strategic layer: an illustrated school-campus map of 12 territories with faction
## ownership, adjacency/requirements, chapter headers and a data-rich side panel.
## Emits deploy_requested when the player commits to a tactical battle.

signal deploy_requested(territory_id: String)
signal inventory_requested
signal crew_requested
signal title_requested

const MAP_RECT := Rect2(0, 30, 420, 308)
const MAP_INNER := Rect2(10, 40, 400, 280)
const SIDE_X := 420.0
const SIDE_W := 220.0

var f_px: Font
var f_pxb: Font
var f_ui: Font
var f_uib: Font
var f_uis: Font

var selected: String = ""
var hover_tid: String = ""
var _t: float = 0.0
var side_bg: Panel
var side_box: VBoxContainer
var modal_layer: Control = null
var _deploy_btn: Button = null
var _gear_btn: Button = null
var _crew_btn: Button = null
var _mod_btn: Button = null
var _locker_btn: Button = null
var _title_btn: Button = null
var notice_text: String = ""
var notice_t: float = 0.0
var selected_pulse: String = ""
var _node_positions: Dictionary = {}
var _label_override := {"rm101": "right", "little_yard": "below", "art_room": "below"}


func _ready() -> void:
	UIKit.full_rect(self)
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP
	f_px = Assets.font("pixel")
	f_pxb = Assets.font("pixel_bold")
	f_ui = Assets.font("ui")
	f_uis = Assets.font("ui_semibold")
	f_uib = Assets.font("ui_bold")
	side_bg = Panel.new()
	side_bg.position = Vector2(SIDE_X, 30)
	side_bg.size = Vector2(SIDE_W, 330)
	side_bg.add_theme_stylebox_override("panel", UIKit.sb(Color(0.07, 0.10, 0.18, 0.985), Color(0, 0, 0, 0), 0))
	side_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(side_bg)
	side_box = VBoxContainer.new()
	side_box.position = Vector2(SIDE_X + 9, 34)
	side_box.size = Vector2(SIDE_W - 18, 322)
	side_box.add_theme_constant_override("separation", 1)
	add_child(side_box)
	Game.territory_changed.connect(_on_state_changed)
	Game.stats_changed.connect(_on_state_changed)
	Game.inventory_changed.connect(_on_state_changed)
	select_default(Game.next_recommended())


func _on_state_changed() -> void:
	if not is_inside_tree():
		return
	if selected == "" or not GameData.territories.has(selected):
		selected = Game.next_recommended()
	_refresh_sidebar()
	queue_redraw()


func open(prefer: String = "") -> void:
	visible = true
	if prefer != "" and GameData.territories.has(prefer):
		selected = prefer
	elif selected == "" or not GameData.territories.has(selected):
		selected = Game.next_recommended()
	_refresh_sidebar()
	queue_redraw()
	if _deploy_btn != null and is_instance_valid(_deploy_btn):
		_deploy_btn.call_deferred("grab_focus")


func select_default(prefer: String = "") -> void:
	if prefer != "" and GameData.territories.has(prefer):
		selected = prefer
	elif selected == "" or not GameData.territories.has(selected):
		selected = Game.next_recommended()
		if selected == "" and not GameData.territory_order.is_empty():
			selected = str(GameData.territory_order[0])
	_refresh_sidebar()
	queue_redraw()


func select(tid: String) -> void:
	if not GameData.territories.has(tid):
		return
	selected = tid
	notice_text = ""
	_refresh_sidebar()
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	notice_t = maxf(0.0, notice_t - delta)
	queue_redraw()


func _is_modal_open() -> bool:
	return modal_layer != null and is_instance_valid(modal_layer)


# ------------------------------------------------------------------ input
func _gui_input(event: InputEvent) -> void:
	if _is_modal_open():
		return
	if event is InputEventMouseMotion:
		var ht: String = _node_at(event.position)
		if ht != hover_tid:
			hover_tid = ht
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if ht != "" else Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not MAP_RECT.has_point(event.position):
			return
		var tid: String = _node_at(event.position)
		if tid == "":
			return
		if event.double_click:
			selected = tid
			_refresh_sidebar()
			_deploy_selected()
		else:
			Audio.play_ui_click()
			select(tid)


func _node_pos(tid: String) -> Vector2:
	var m: Dictionary = GameData.territory(tid).get("map", {})
	return MAP_INNER.position + Vector2(float(m.get("x", 0.5)) * MAP_INNER.size.x, float(m.get("y", 0.5)) * MAP_INNER.size.y)


func _radius(tid: String) -> float:
	var m: Dictionary = GameData.territory(tid).get("map", {})
	return float(m.get("r", 0.08)) * MAP_INNER.size.x


func _node_at(pos: Vector2) -> String:
	var best := ""
	var best_d: float = 22.0
	for tid in GameData.territory_order:
		var p: Vector2 = _node_pos(str(tid))
		var d: float = p.distance_to(pos)
		if d < best_d:
			best_d = d
			best = str(tid)
	return best


# ------------------------------------------------------------------ map drawing
func _draw() -> void:
	# backdrop fills the content area under the map
	draw_rect(Rect2(0, 30, SIDE_X, 330), Color(0.055, 0.085, 0.145))
	_draw_campus_backdrop()
	_draw_connections()
	_draw_regions()
	_draw_nodes()
	_draw_legend()
	_draw_top_bar()
	# side panel divider
	draw_rect(Rect2(SIDE_X, 30, 2, 330), Color(0.96, 0.78, 0.34, 0.85))
	# notice flash
	if notice_t > 0.0:
		var a: float = clampf(notice_t / 0.5, 0.0, 1.0)
		draw_rect(Rect2(0, 306, SIDE_X, 20), Color(0.45, 0.1, 0.1, 0.85 * a))
		_txt(SIDE_X * 0.5, 309, notice_text, 8, Color(1.0, 0.86, 0.75, a), f_pxb, 1)


func _draw_campus_backdrop() -> void:
	var R := MAP_RECT
	draw_rect(R, Color(0.055, 0.085, 0.14))
	# grid
	var step: float = 20.0
	var gx: float = R.position.x
	while gx < R.end.x:
		draw_line(Vector2(gx, R.position.y), Vector2(gx, R.end.y), Color(0.3, 0.42, 0.6, 0.07), 1.0)
		gx += step
	var gy: float = R.position.y
	while gy < R.end.y:
		draw_line(Vector2(R.position.x, gy), Vector2(R.end.x, gy), Color(0.3, 0.42, 0.6, 0.07), 1.0)
		gy += step
	# campus lawn
	draw_rect(Rect2(14, 38, 392, 290), Color(0.16, 0.27, 0.2, 0.6))
	draw_rect(Rect2(20, 46, 380, 274), Color(0.2, 0.34, 0.23, 0.35))
	# winding path (decor)
	draw_polyline(PackedVector2Array([Vector2(60, 270), Vector2(100, 252), Vector2(150, 320), Vector2(210, 300)]), Color(0.62, 0.55, 0.4, 0.35), 5.0)
	draw_polyline(PackedVector2Array([Vector2(250, 250), Vector2(290, 220), Vector2(350, 200), Vector2(390, 160)]), Color(0.62, 0.55, 0.4, 0.3), 5.0)
	# building footprints
	var blocks := [
		[Rect2(46, 84, 196, 164), Color(0.20, 0.27, 0.42), Color(0.45, 0.58, 0.8), "MAIN BUILDING"],
		[Rect2(164, 64, 78, 44), Color(0.34, 0.28, 0.22), Color(0.8, 0.64, 0.42), "CAFETERIA"],
		[Rect2(262, 66, 68, 54), Color(0.2, 0.31, 0.4), Color(0.5, 0.72, 0.86), "GYM"],
		[Rect2(318, 124, 68, 64), Color(0.26, 0.23, 0.36), Color(0.66, 0.56, 0.86), "SCIENCE WING"],
		[Rect2(246, 150, 62, 52), Color(0.18, 0.27, 0.36), Color(0.46, 0.68, 0.84), "LAB 404"],
		[Rect2(222, 252, 86, 44), Color(0.32, 0.2, 0.22), Color(0.82, 0.46, 0.46), "ADMIN"],
		[Rect2(104, 260, 94, 40), Color(0.24, 0.2, 0.32), Color(0.62, 0.48, 0.8), "AUDITORIUM"],
		[Rect2(296, 206, 96, 62), Color(0.16, 0.3, 0.2), Color(0.44, 0.7, 0.46), "BIG YARD"],
		[Rect2(26, 192, 74, 60), Color(0.16, 0.3, 0.22), Color(0.44, 0.7, 0.46), "PLAYGROUND"],
	]
	for b in blocks:
		var r: Rect2 = b[0]
		var fill: Color = b[1]
		var line: Color = b[2]
		# drop shadow + roof
		draw_rect(Rect2(r.position.x + 3, r.position.y + 3, r.size.x, r.size.y), Color(0, 0, 0, 0.28))
		draw_rect(r, Color(fill.r, fill.g, fill.b, 0.82))
		# roof ridge detail
		draw_line(Vector2(r.position.x + 4, r.position.y + 4), Vector2(r.end.x - 4, r.position.y + 4), Color(1, 1, 1, 0.07), 2.0)
		draw_rect(r, Color(line.r, line.g, line.b, 0.55), false, 1.0)
		_txt(r.position.x + 4, r.position.y + 3, str(b[3]), 6, Color(line.r, line.g, line.b, 0.72), f_pxb)
	# little yard trees & track ring
	for i in range(14):
		var tx: float = 26.0 + fmod(float(i * 73 + 17), 376.0)
		var ty: float = 48.0 + fmod(float(i * 131 + 31), 264.0)
		# keep trees mostly at edges, not on top of buildings
		if tx > 46 and tx < 242 and ty > 84 and ty < 248:
			continue
		draw_circle(Vector2(tx, ty), 3.0, Color(0.18, 0.42, 0.26, 0.8))
		draw_circle(Vector2(tx - 0.8, ty - 0.8), 1.4, Color(0.36, 0.62, 0.36, 0.7))
	# track oval around big yard
	draw_rect(Rect2(302, 212, 84, 50), Color(0.62, 0.34, 0.24, 0.35), false, 2.0)
	# compass + edge fade
	var cpos := Vector2(MAP_RECT.end.x - 24, 52)
	draw_circle(cpos, 11.0, Color(0.05, 0.08, 0.13, 0.75))
	draw_arc(cpos, 11.0, 0, TAU, 20, Color(0.95, 0.8, 0.45, 0.6), 1.0)
	draw_colored_polygon(PackedVector2Array([cpos + Vector2(0, -8), cpos + Vector2(3, 2), cpos + Vector2(-3, 2)]), Color(1.0, 0.55, 0.3, 0.95))
	_txt(cpos.x, cpos.y + 2, "N", 6, Color(0.95, 0.9, 0.8, 0.9), f_pxb, 1)
	draw_rect(MAP_RECT, Color(0, 0, 0, 0), false, 1.0)


func _draw_connections() -> void:
	var seen := {}
	for tid in GameData.territory_order:
		var a: String = str(tid)
		var t: Dictionary = GameData.territory(a)
		for c in t.get("connections", []):
			var b: String = str(c)
			var key: String = a + "|" + b if a < b else b + "|" + a
			if seen.has(key):
				continue
			seen[key] = true
			var pa: Vector2 = _node_pos(a)
			var pb: Vector2 = _node_pos(b)
			var oa: bool = Game.is_owned(a)
			var ob: bool = Game.is_owned(b)
			var col := Color(0.55, 0.66, 0.86, 0.26)
			var w: float = 1.6
			var ra: String = str(t.get("route_id", ""))
			var rb: String = str(GameData.territory(b).get("route_id", ""))
			var lane: String = ra if (ra != "" and ra == rb) else (rb if (ra == "" or a == "auditorium") and rb != "" else "")
			if lane != "":
				if lane == "WATCH":
					col = Color(1.0, 0.74, 0.3, 0.35)
				elif lane == "MAIN":
					col = Color(0.3, 0.86, 0.82, 0.35)
				else:
					col = Color(0.78, 0.56, 0.98, 0.35)
				w = 2.0
				if oa or ob:
					col.a = 0.62
					w = 2.4
				if oa and ob:
					col.a = 0.9
					w = 3.0
			elif oa and ob:
				col = Color(1.0, 0.82, 0.35, 0.75)
				w = 2.4
			elif oa or ob:
				var other: String = b if oa else a
				if Game.is_available(other):
					col = Color(0.35, 0.9, 0.86, 0.7)
					w = 2.0
				else:
					col = Color(0.55, 0.66, 0.86, 0.38)
			# selected territory connections glow brighter
			if a == selected or b == selected:
				col = Color(minf(1.0, col.r + 0.2), minf(1.0, col.g + 0.2), minf(1.0, col.b + 0.2), minf(1.0, col.a + 0.25))
				w += 0.6
			draw_line(pa, pb, Color(0.02, 0.03, 0.06, 0.7), w + 2.0)
			draw_line(pa, pb, col, w)


func _blob_points(tid: String) -> PackedVector2Array:
	var c: Vector2 = _node_pos(tid)
	var rad: float = _radius(tid) * 0.88
	var pts := PackedVector2Array()
	var seed_f: float = float(int(tid.hash()) % 628) * 0.01
	for i in range(10):
		var ang: float = TAU * float(i) / 10.0
		var rr: float = rad * (0.82 + 0.16 * sin(ang * 3.0 + seed_f) + 0.08 * cos(ang * 2.0 - seed_f * 1.7))
		pts.append(c + Vector2(cos(ang), sin(ang) * 0.86) * rr)
	return pts


func _draw_regions() -> void:
	for tid in GameData.territory_order:
		var id: String = str(tid)
		var t: Dictionary = GameData.territory(id)
		var fac_col: Color = Color(str(GameData.faction(str(t.get("faction", ""))).get("color", "#888888")))
		var pts: PackedVector2Array = _blob_points(id)
		var owned: bool = Game.is_owned(id)
		var avail: bool = Game.is_available(id)
		var fill: Color
		var line: Color
		if owned:
			fill = Color(1.0, 0.8, 0.3, 0.26)
			line = Color(1.0, 0.84, 0.38, 0.9)
		elif avail:
			var pulse: float = 0.5 + 0.5 * sin(_t * 3.2 + float(tid.hash() % 7))
			fill = Color(fac_col.r, fac_col.g, fac_col.b, 0.2 + 0.08 * pulse)
			line = Color(fac_col.r, fac_col.g, fac_col.b, 0.85)
		else:
			fill = Color(fac_col.r * 0.35, fac_col.g * 0.35, fac_col.b * 0.35, 0.35)
			line = Color(0.42, 0.48, 0.6, 0.45)
		if id == selected or id == hover_tid:
			fill = Color(minf(1.0, fill.r + 0.08), minf(1.0, fill.g + 0.08), minf(1.0, fill.b + 0.08), minf(0.6, fill.a + 0.12))
			line = line.lightened(0.25)
		draw_colored_polygon(pts, fill)
		var closed: PackedVector2Array = pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, Color(0.02, 0.03, 0.06, 0.6), 3.0)
		draw_polyline(closed, line, 1.6)
		if id == selected:
			# animated dashes around the active territory
			draw_arc(_node_pos(id), _radius(id) * 1.08, _t * 0.8, _t * 0.8 + PI * 1.4, 18, Color(1.0, 0.86, 0.4, 0.55), 1.4)
			draw_arc(_node_pos(id), _radius(id) * 1.08, _t * 0.8 + PI, _t * 0.8 + PI * 2.4, 18, Color(1.0, 0.86, 0.4, 0.55), 1.4)


func _draw_nodes() -> void:
	for tid in GameData.territory_order:
		var id: String = str(tid)
		var t: Dictionary = GameData.territory(id)
		var p: Vector2 = _node_pos(id)
		var fac_col: Color = Color(str(GameData.faction(str(t.get("faction", ""))).get("color", "#888888")))
		var owned: bool = Game.is_owned(id)
		var avail: bool = Game.is_available(id)
		var locked: bool = not owned and not avail
		var m: Dictionary = t.get("map", {})
		var lvl: int = int(t.get("level", 1))
		var rad: float = 10.0 if not locked else 8.0
		# grounding shadow
		draw_circle(p + Vector2(1.5, 2.5), rad + 2.0, Color(0, 0, 0, 0.5))
		if avail:
			var pulse: float = 0.5 + 0.5 * sin(_t * 4.0 + float(tid.hash() % 9))
			draw_arc(p, rad + 4.0 + pulse * 2.2, 0, TAU, 24, Color(fac_col.r, fac_col.g, fac_col.b, 0.35 + 0.35 * pulse), 1.6)
		if id == selected:
			var sel_pulse: float = 0.5 + 0.5 * sin(_t * 5.0)
			draw_arc(p, rad + 6.0 + sel_pulse * 1.8, 0, TAU, 24, Color(1.0, 0.86, 0.38, 0.95), 2.2)
			draw_arc(p, rad + 10.0, 0, TAU, 24, Color(1.0, 0.86, 0.38, 0.25), 1.0)
		# fill
		var fill: Color
		var rim: Color
		if owned:
			fill = Color(0.98, 0.8, 0.3)
			rim = Color(1.0, 0.97, 0.82)
		elif avail:
			fill = fac_col
			rim = Color(0.97, 0.98, 1.0)
		else:
			fill = Color(0.2, 0.24, 0.33)
			rim = Color(0.5, 0.56, 0.68)
		draw_circle(p, rad, Color(0.03, 0.04, 0.08))
		draw_circle(p, rad - 1.2, fill)
		draw_arc(p, rad, 0, TAU, 22, rim, 1.8)
		if owned:
			# star-ish check mark
			draw_polyline(PackedVector2Array([p + Vector2(-4.2, 0.4), p + Vector2(-1.2, 3.4), p + Vector2(4.6, -3.2)]), Color(0.1, 0.08, 0.04), 2.2)
		else:
			_txt(p.x, p.y - 4.5, str(lvl), 8, Color(1, 1, 1) if avail else Color(0.68, 0.74, 0.86), f_pxb, 1)
		if locked:
			# tiny padlock
			var lp: Vector2 = p + Vector2(rad - 1.0, -rad + 1.0)
			draw_circle(lp, 4.2, Color(0.05, 0.07, 0.12))
			draw_arc(lp + Vector2(0, -1.0), 2.1, PI, TAU, 8, Color(0.75, 0.8, 0.9), 1.3)
			draw_rect(Rect2(lp.x - 2.8, lp.y - 0.4, 5.6, 4.2), Color(0.75, 0.8, 0.9))
		# best-rank medal badge on the node
		var brk: String = Game.best_rank(id)
		if brk != "":
			var bp: Vector2 = p + Vector2(rad * 0.78, -rad * 0.78)
			var bcol: Color = Color(1.0, 0.84, 0.3) if brk == "S" else (Color(0.56, 0.86, 1.0) if brk == "A" else (Color(0.62, 0.9, 0.66) if brk == "B" else Color(0.72, 0.74, 0.8)))
			draw_circle(bp, 6.2, Color(0.03, 0.04, 0.08))
			draw_circle(bp, 5.2, bcol)
			_txt(bp.x, bp.y - 4.6, brk, 7, Color(0.08, 0.07, 0.04), f_pxb, 1)
		# labels
		var side: String = str(_label_override.get(id, m.get("label", "right")))
		var name_str: String = str(t.get("name", id)).to_upper()
		var status: String = "HELD" if owned else ("OPEN  •  FIGHT!" if avail else "LOCKED")
		var name_col: Color = Color(1.0, 0.9, 0.62) if owned else (Color(0.95, 0.98, 1.0) if avail else Color(0.62, 0.68, 0.8))
		var stat_col: Color = Color(1.0, 0.8, 0.3) if owned else (Color(0.45, 0.95, 0.88) if avail else Color(0.48, 0.54, 0.66))
		var name_size: int = 7
		var line1: String = name_str
		var line2: String = "LV %d  •  %s" % [lvl, status]
		var show_line2: bool = (id == selected) or avail
		if side == "below":
			_txt(p.x, p.y + rad + 3, line1, name_size, name_col, f_pxb, 1)
			if show_line2:
				_txt(p.x, p.y + rad + 12, line2, 6, stat_col, f_pxb, 1)
		elif side == "left":
			_txt(p.x - rad - 6, p.y - 8, line1, name_size, name_col, f_pxb, 2)
			if show_line2:
				_txt(p.x - rad - 6, p.y + 3, line2, 6, stat_col, f_pxb, 2)
		else:
			_txt(p.x + rad + 6, p.y - 8, line1, name_size, name_col, f_pxb)
			if show_line2:
				_txt(p.x + rad + 6, p.y + 3, line2, 6, stat_col, f_pxb)


func _draw_legend() -> void:
	var y: float = 340.0
	draw_rect(Rect2(0, 338, SIDE_X, 22), Color(0.05, 0.075, 0.13, 0.96))
	draw_rect(Rect2(0, 338, SIDE_X, 1), Color(0.95, 0.78, 0.36, 0.5))
	var x: float = 10.0
	draw_circle(Vector2(x + 4, y + 10), 4.0, Color(0.98, 0.8, 0.3)); _txt(x + 12, y + 6, "HELD", 7, Color(0.96, 0.9, 0.78), f_pxb); x += 52
	draw_circle(Vector2(x + 4, y + 10), 4.0, Color(0.35, 0.9, 0.86)); _txt(x + 12, y + 6, "OPEN", 7, Color(0.96, 0.9, 0.78), f_pxb); x += 52
	draw_circle(Vector2(x + 4, y + 10), 4.0, Color(0.3, 0.35, 0.46)); _txt(x + 12, y + 6, "LOCKED", 7, Color(0.7, 0.76, 0.86), f_pxb); x += 64
	_txt(634, y + 7, "LB/RB OR ←/→ SELECT  •  A DEPLOY  •  MOUSE OK", 6, Color(0.68, 0.74, 0.86, 0.8), f_px, 2)
	# route lane mini-legend with visited/completed markers
	var lx: float = 246.0
	for rid in ["WATCH", "MAIN", "HOME"]:
		var rc: Color = Color(1.0, 0.74, 0.3) if rid == "WATCH" else (Color(0.3, 0.86, 0.82) if rid == "MAIN" else Color(0.78, 0.56, 0.98))
		var prog: Array = Game.route_progress(rid)
		draw_rect(Rect2(lx, y + 8, 12, 3), rc if Game.route_visited(rid) else Color(rc.r, rc.g, rc.b, 0.4), true)
		_txt(lx + 15, y + 5, "%s %d/%d" % [rid, int(prog[0]), int(prog[1])], 6, rc if Game.route_visited(rid) else Color(rc.r, rc.g, rc.b, 0.55), f_px)
		lx += 46.0


func _draw_top_bar() -> void:
	draw_rect(Rect2(0, 0, 640, 30), Color(0.04, 0.06, 0.11, 0.985))
	draw_rect(Rect2(0, 29, 640, 1), Color(0.95, 0.78, 0.36, 0.8))
	_txt(8, 3, "HALLS OF POWER", 14, Color(1.0, 0.82, 0.28), f_uib)
	_txt(9, 18, "CAMPAIGN MAP", 6, Color(0.55, 0.88, 0.86), f_pxb)
	# chapter context for the selected territory
	var t: Dictionary = GameData.territory(selected)
	var g: Dictionary = GameData.grade(int(t.get("grade", 1)))
	var chap: String = "%s  //  %s" % [str(g.get("chapter", "CHAPTER")), str(g.get("title", ""))]
	_txt(300, 4, chap, 9, Color(0.95, 0.93, 0.84), f_uib, 1)
	_txt(300, 16, "%s  •  %s" % [str(g.get("range", "")), str(g.get("name", ""))], 6, Color(0.68, 0.76, 0.9), f_px, 1)
	# right side: territories, money, level
	var xp_frac: float = float(Game.xp()) / maxf(1.0, float(Game.xp_needed()))
	_txt(490, 12, "%d / %d" % [Game.owned_count(), Game.total_territories()], 9, Color(0.55, 0.95, 0.86), f_pxb, 2)
	_txt(490, 3, "HELD", 6, Color(0.62, 0.7, 0.86), f_px, 2)
	draw_rect(Rect2(452, 24, 38, 2), Color(0.14, 0.17, 0.25))
	draw_rect(Rect2(452, 24, 38 * clampf(xp_frac, 0.0, 1.0), 2), Color(0.35, 0.78, 0.95))
	_txt(560, 12, "$%d" % Game.money(), 11, Color(1.0, 0.84, 0.36), f_pxb, 2)
	_txt(560, 3, "LUNCH $", 6, Color(0.62, 0.7, 0.86), f_px, 2)
	_txt(632, 11, "LV %d" % Game.level(), 12, Color(1, 1, 1), f_pxb, 2)
	_txt(632, 2, "LEVEL", 6, Color(0.62, 0.7, 0.86), f_px, 2)


# ------------------------------------------------------------------ sidebar
func _clear_box(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _refresh_sidebar() -> void:
	if side_box == null:
		return
	_clear_box(side_box)
	var t: Dictionary = GameData.territory(selected)
	if t.is_empty():
		return
	var tid: String = selected
	var owned: bool = Game.is_owned(tid)
	var avail: bool = Game.is_available(tid)
	var locked: bool = not owned and not avail
	var fac: Dictionary = GameData.faction(str(t.get("faction", "")))
	var fac_col: Color = Color(str(fac.get("color", "#3f86f0")))
	var g: Dictionary = GameData.grade(int(t.get("grade", 1)))
	var boss: Dictionary = GameData.leader(str(t.get("leader", "")))
	var enc: Dictionary = GameData.encounter(tid)

	# header row
	var head := UIKit.hbox(4)
	side_box.add_child(head)
	var chap_lbl := UIKit.label("%s  •  %s" % [str(g.get("chapter", "")).replace("CHAPTER ", "CH. "), str(g.get("range", ""))], 7, UIKit.GOLD, "pixel_bold")
	chap_lbl.clip_text = true
	chap_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(chap_lbl)
	var badge := UIKit.label("HELD" if owned else ("OPEN" if avail else "LOCKED"), 7, UIKit.GOLD if owned else (UIKit.TEAL if avail else UIKit.DIM), "pixel_bold")
	badge.custom_minimum_size.x = 42
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(badge)
	# title + subtitle
	var name_lbl := UIKit.label(str(t.get("name", tid)).to_upper(), 17, UIKit.INK, "ui_bold")
	name_lbl.clip_text = true
	side_box.add_child(name_lbl)
	side_box.add_child(UIKit.label(str(t.get("subtitle", "")), 9, UIKit.MUTED, "ui"))
	# faction + level row
	var frow := UIKit.hbox(5)
	side_box.add_child(frow)
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UIKit.sb(Color(fac_col.r * 0.28, fac_col.g * 0.28, fac_col.b * 0.28, 1.0), Color(fac_col.r, fac_col.g, fac_col.b, 0.9), 1, 2))
	var chip_l := UIKit.label(str(fac.get("short", "RIVALS")), 7, Color(fac_col.r * 0.5 + 0.5, fac_col.g * 0.5 + 0.5, fac_col.b * 0.5 + 0.5), "pixel_bold")
	chip.add_child(chip_l)
	frow.add_child(chip)
	var lvl_lbl := UIKit.label("ENEMY LV %d" % int(t.get("level", 1)), 8, UIKit.GOLD_SOFT, "pixel_bold")
	lvl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	frow.add_child(lvl_lbl)
	side_box.add_child(UIKit.hsep(Color(0.3, 0.36, 0.52, 0.6), 1))
	# description
	var desc_lbl := UIKit.label_wrapped(str(t.get("desc", "")), 8, Color(0.86, 0.89, 0.96), "ui", 200)
	side_box.add_child(desc_lbl)
	# intel
	var intel_lbl := UIKit.label_wrapped("INTEL: " + str(t.get("intel", "")), 8, Color(fac_col.r * 0.55 + 0.45, fac_col.g * 0.55 + 0.45, fac_col.b * 0.55 + 0.45), "ui_semibold", 200)
	side_box.add_child(intel_lbl)
	var best_rk: String = Game.best_rank(selected)
	var btime: float = Game.best_time(selected)
	var rk_txt: String = ("BEST RANK: %s" % best_rk) if best_rk != "" else "BEST RANK: —"
	if btime > 0.0:
		rk_txt += "   //   BEST TIME: %d:%02d" % [int(btime) / 60, int(btime) % 60]
	var rk_lbl := UIKit.label(rk_txt, 8, UIKit.GOLD_SOFT if best_rk != "" else Color(0.62, 0.68, 0.8), "pixel_bold")
	side_box.add_child(rk_lbl)
	if str(t.get("route_id", "")) != "":
		var rid: String = str(t.get("route_id", ""))
		var rcol: Color = Color(1.0, 0.76, 0.36) if rid == "WATCH" else (Color(0.35, 0.88, 0.84) if rid == "MAIN" else Color(0.8, 0.6, 1.0))
		var rstat: String = "LANE CLEARED" if Game.route_complete(rid) else ("LANE FINAL" if bool(t.get("route_final", false)) else "IN PROGRESS")
		var route_lbl := UIKit.label("ROUTE: %s  •  STEP %d/4  •  %s" % [str(t.get("route_name", rid)), int(t.get("route_step", 1)), rstat], 8, rcol, "pixel_bold")
		side_box.add_child(route_lbl)
	# reward card
	var reward: Dictionary = t.get("reward", {})
	var rcard := PanelContainer.new()
	rcard.add_theme_stylebox_override("panel", UIKit.sb(Color(0.05, 0.075, 0.13, 0.9), Color(0.32, 0.4, 0.56, 0.7), 1, 3))
	side_box.add_child(rcard)
	var rv := UIKit.vbox(0)
	rcard.add_child(rv)
	var rrow := UIKit.hbox(4)
	rv.add_child(rrow)
	var rlab := UIKit.label("REWARD", 7, UIKit.GOLD, "pixel_bold")
	rlab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rrow.add_child(rlab)
	var rar: String = str(reward.get("guaranteed_rarity", "uncommon"))
	rrow.add_child(UIKit.label(str(GameData.rarity(rar).get("name", rar)).to_upper() + "+ ITEM", 7, GameData.rarity_color(rar), "pixel_bold"))
	rv.add_child(UIKit.label("%d XP  •  $%d  •  ITEM LV %d%s" % [int(reward.get("xp", 0)), int(reward.get("money", 0)), int(reward.get("item_level", 1)), ("" if not owned else "  (skirmish 35%)")], 9, UIKit.INK, "ui_semibold"))
	# bonus card
	var bcard := PanelContainer.new()
	bcard.add_theme_stylebox_override("panel", UIKit.sb(Color(0.055, 0.095, 0.11, 0.9), Color(0.24, 0.56, 0.52, 0.8), 1, 3))
	side_box.add_child(bcard)
	var bv := UIKit.vbox(0)
	bcard.add_child(bv)
	var brow := UIKit.hbox(4)
	bv.add_child(brow)
	var blab := UIKit.label("TERRITORY BONUS", 7, UIKit.TEAL, "pixel_bold")
	blab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow.add_child(blab)
	brow.add_child(UIKit.label("ACTIVE" if owned else "ON CAPTURE", 7, UIKit.GREEN if owned else UIKit.MUTED, "pixel_bold"))
	bv.add_child(UIKit.label_wrapped(str(t.get("bonus_text", "")), 8, Color(0.82, 0.96, 0.9), "ui_semibold", 192))
	# boss line
	var boss_txt: String = "BOSS: %s — %s" % [str(boss.get("name", "?")), str(boss.get("epithet", ""))]
	var boss_lbl := UIKit.label_wrapped(boss_txt, 8, Color(1.0, 0.78, 0.68), "ui_semibold", 200)
	side_box.add_child(boss_lbl)
	# challenge modifier selector (cycle through clean modifier pipeline)
	var mod_btn = UIKit.button("CHALLENGE: " + Game.modifier_label(), Color(0.92, 0.66, 0.36), false, Vector2(202, 24), 10)
	_mod_btn = mod_btn
	mod_btn.pressed.connect(func():
		Game.cycle_modifier()
		mod_btn.text = "CHALLENGE: " + Game.modifier_label()
		notice_text = "CHALLENGE: " + Game.modifier_label() + (" — no snacks, no healing" if Game.active_modifier == "no_snacks" else (" — Heelys locked, no jumping" if Game.active_modifier == "heelys_only" else (" — weapon damage −45%" if Game.active_modifier == "swordless" else " — standard rules")))
		notice_t = 2.0
	)
	side_box.add_child(mod_btn)
	# deploy button + secondary
	var deploy_btn: Button
	if owned:
		deploy_btn = UIKit.button("SKIRMISH  (REPLAY)", UIKit.TEAL, false, Vector2(202, 26), 12)
		deploy_btn.pressed.connect(_deploy_selected)
	elif avail:
		deploy_btn = UIKit.button("DEPLOY  →", UIKit.GOLD, true, Vector2(202, 28), 14)
		deploy_btn.pressed.connect(_deploy_selected)
	else:
		deploy_btn = UIKit.button("LOCKED", UIKit.DIM, false, Vector2(202, 26), 11)
		deploy_btn.pressed.connect(_deploy_selected)
	side_box.add_child(deploy_btn)
	_deploy_btn = deploy_btn
	if locked:
		var reason_lbl := UIKit.label_wrapped(Game.availability_reason(tid), 7, UIKit.MUTED, "ui", 200)
		side_box.add_child(reason_lbl)
	if notice_t > 0.0 and notice_text != "":
		side_box.add_child(UIKit.label(notice_text, 8, Color(1.0, 0.62, 0.5), "ui_bold"))
	# button row: gear + crew + mystery locker
	var row := UIKit.hbox(4)
	side_box.add_child(row)
	var gear_btn := UIKit.button("GEAR", UIKit.GOLD_SOFT, false, Vector2(48, 22), 9)
	_gear_btn = gear_btn
	gear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear_btn.tooltip_text = "Gear, backpack, attributes and training [TAB]"
	gear_btn.pressed.connect(func(): inventory_requested.emit())
	row.add_child(gear_btn)
	var crew_btn := UIKit.button("CREW [C]", UIKit.TEAL, false, Vector2(56, 22), 9)
	_crew_btn = crew_btn
	crew_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crew_btn.tooltip_text = "Classmates, perks, gear and who fights with you"
	crew_btn.pressed.connect(func(): crew_requested.emit())
	row.add_child(crew_btn)
	var locker_btn := UIKit.button("LOCKER $%d" % Game.mystery_locker_cost(), UIKit.TEAL, false, Vector2(72, 22), 9)
	_locker_btn = locker_btn
	locker_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	locker_btn.pressed.connect(_open_locker)
	row.add_child(locker_btn)
	var title_btn := UIKit.button("TITLE / SAVE & QUIT", UIKit.DIM, false, Vector2(202, 18), 8)
	_title_btn = title_btn
	title_btn.pressed.connect(func(): title_requested.emit())
	side_box.add_child(title_btn)
	_wire_focus()
	_ensure_focus.call_deferred()


func _wire_focus() -> void:
	var chain: Array = [_mod_btn, _deploy_btn, _gear_btn, _crew_btn, _locker_btn, _title_btn]
	var n: int = chain.size()
	for i in range(n):
		var b = chain[i]
		if b == null or not is_instance_valid(b):
			continue
		var up = chain[(i - 1 + n) % n]
		var dn = chain[(i + 1) % n]
		if up != null and is_instance_valid(up):
			(b as Button).focus_neighbor_top = (b as Button).get_path_to(up)
		if dn != null and is_instance_valid(dn):
			(b as Button).focus_neighbor_bottom = (b as Button).get_path_to(dn)
	if _gear_btn != null and _crew_btn != null and _locker_btn != null:
		_gear_btn.focus_neighbor_right = _gear_btn.get_path_to(_crew_btn)
		_gear_btn.focus_neighbor_left = _gear_btn.get_path_to(_gear_btn)
		_crew_btn.focus_neighbor_left = _crew_btn.get_path_to(_gear_btn)
		_crew_btn.focus_neighbor_right = _crew_btn.get_path_to(_locker_btn)
		_locker_btn.focus_neighbor_left = _locker_btn.get_path_to(_crew_btn)
		_locker_btn.focus_neighbor_right = _locker_btn.get_path_to(_locker_btn)


func _ensure_focus() -> void:
	if not visible or _is_modal_open():
		return
	var fo: Control = get_viewport().gui_get_focus_owner()
	if fo != null and is_instance_valid(fo) and is_ancestor_of(fo):
		return
	var cand: Button = null
	if _deploy_btn != null and is_instance_valid(_deploy_btn):
		cand = _deploy_btn
	elif _gear_btn != null and is_instance_valid(_gear_btn):
		cand = _gear_btn
	if cand != null:
		cand.grab_focus()


func _cycle_node(dir: int) -> void:
	var order: Array = GameData.territory_order
	if order.is_empty():
		return
	var i: int = order.find(selected)
	if i < 0:
		i = 0
	var tid: String = str(order[wrapi(i + dir, 0, order.size())])
	Audio.play_ui_hover()
	select(tid)


func _input(event: InputEvent) -> void:
	if not visible or _is_modal_open():
		return
	if event is InputEventJoypadButton and event.pressed and not event.echo:
		var bi: int = (event as InputEventJoypadButton).button_index
		if bi == JOY_BUTTON_LEFT_SHOULDER:
			get_viewport().set_input_as_handled()
			_cycle_node(-1)
			return
		if bi == JOY_BUTTON_RIGHT_SHOULDER:
			get_viewport().set_input_as_handled()
			_cycle_node(1)
			return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		var fo: Control = get_viewport().gui_get_focus_owner()
		if fo == null or fo == _deploy_btn or fo == _mod_btn:
			get_viewport().set_input_as_handled()
			_cycle_node(-1 if event.is_action_pressed("ui_left") else 1)


func _deploy_selected() -> void:
	if selected == "" or Game.is_locked(selected):
		if selected != "":
			notice_text = Game.availability_reason(selected).to_upper()
			notice_t = 2.2
			Audio.sfx("ui_back", 1.0, -4.0)
			_refresh_sidebar()
		return
	Audio.play_ui_click()
	deploy_requested.emit(selected)


func _open_locker() -> void:
	if _is_modal_open():
		return
	var res: Dictionary = Game.buy_mystery_item()
	if res.is_empty():
		notice_text = "NOT ENOUGH LUNCH MONEY  (need $%d)" % Game.mystery_locker_cost()
		notice_t = 2.4
		Audio.sfx("ui_back", 1.0, -4.0)
		_refresh_sidebar()
		return
	Audio.sfx("pickup", 1.0, -3.0)
	_show_item_popup(res.get("item", {}), res)


# ------------------------------------------------------------------ popups
func _make_modal_base(w: float, h: float) -> VBoxContainer:
	if _is_modal_open():
		modal_layer.queue_free()
	modal_layer = Control.new()
	UIKit.full_rect(modal_layer)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(modal_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.82)
	UIKit.full_rect(dim)
	modal_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.panel_style(UIKit.GOLD, UIKit.PANEL, 1, 8))
	panel.position = Vector2((640.0 - w) * 0.5, (360.0 - h) * 0.5)
	panel.size = Vector2(w, h)
	modal_layer.add_child(panel)
	var v := UIKit.vbox(4)
	panel.add_child(v)
	return v


func _close_modal() -> void:
	if modal_layer != null and is_instance_valid(modal_layer):
		modal_layer.visible = false
		modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		modal_layer.queue_free()
	modal_layer = null


func close_modal() -> void:
	_close_modal()


func _show_item_popup(item: Dictionary, info: Dictionary) -> void:
	if item.is_empty():
		return
	var rcol: Color = GameData.rarity_color(str(item.get("rarity", "common")))
	var v: VBoxContainer = _make_modal_base(410, 258)
	v.add_child(UIKit.label("MYSTERY LOCKER", 8, UIKit.GOLD, "pixel_bold"))
	var pop_name := UIKit.label(GameData.display_name(item), 15, rcol, "ui_bold", HORIZONTAL_ALIGNMENT_CENTER)
	pop_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pop_name.custom_minimum_size.x = 380
	v.add_child(pop_name)
	v.add_child(UIKit.label(UIKit.item_subtitle(item), 8, UIKit.MUTED, "pixel_bold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.hsep(Color(0.32, 0.4, 0.56, 0.7), 1))
	var stats_lbl := UIKit.label_wrapped("  •  ".join(GameData.item_stat_lines(item)), 10, UIKit.INK, "ui_semibold", 378)
	v.add_child(stats_lbl)
	v.add_child(UIKit.label_wrapped(str(item.get("flavor", "")), 8, UIKit.MUTED, "ui", 378))
	v.add_child(UIKit.spacer(2))
	var row := UIKit.hbox(6)
	v.add_child(row)
	var equipped_already: bool = Game.is_equipped(str(item.get("id", "")))
	if equipped_already:
		row.add_child(UIKit.label("EQUIPPED", 9, UIKit.GREEN, "pixel_bold"))
	else:
		var eq := UIKit.button("EQUIP  ★" + ("  UPGRADE" if bool(info.get("upgrade", false)) else ""), rcol, true, Vector2(0, 26), 11)
		eq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eq.pressed.connect(func():
			Game.equip(str(item.get("id", "")))
			Game.save_game()
			Audio.sfx("ui_confirm", 1.0, -3.0)
			_close_modal()
			_refresh_sidebar()
			queue_redraw()
		)
		row.add_child(eq)
	var keep := UIKit.button("KEEP IN BAG", UIKit.MUTED, false, Vector2(0, 26), 10)
	keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keep.pressed.connect(_close_modal)
	row.add_child(keep)


var _story_page: int = 0


func show_story_intro() -> void:
	if _is_modal_open():
		return
	_story_page = 0
	_render_story_page()


func _story_skip_pressed() -> void:
	Game.set_flag("intro_seen", true)
	Game.save_game()
	_close_modal()


func _render_story_page() -> void:
	_close_modal()
	if _story_page <= 0:
		var v0: VBoxContainer = _make_modal_base(510, 236)
		v0.add_child(UIKit.label("PINECREST MIDDLE SCHOOL  //  MONDAY, 8:03 AM", 8, UIKit.GOLD, "pixel_bold"))
		v0.add_child(UIKit.label("PRINCIPAL POWERS  //  LOUDSPEAKER", 24, UIKit.INK, "ui_bold"))
		v0.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))
		v0.add_child(UIKit.label_wrapped("\"A new student joined us today. Please do not learn their name.\"", 14, Color(1.0, 0.88, 0.5), "ui_bold", 490))
		v0.add_child(UIKit.label_wrapped("The intercom clicks. Somewhere in the office, a man with a permanent record and a microphone has decided this is his school. He has not met you yet.", 10, Color(0.9, 0.92, 0.98), "ui", 490))
		v0.add_child(UIKit.label_wrapped("He is about to have a very loud semester.", 10, UIKit.MUTED, "ui", 490))
		if Audio.has_voice("principal_1"):
			Audio.voice("principal_1")
		v0.add_child(UIKit.spacer(4))
		var r0 := UIKit.hbox(6)
		v0.add_child(r0)
		var next0 := UIKit.button("NEXT  →", UIKit.GOLD, true, Vector2(200, 30), 12)
		r0.add_child(next0)
		next0.pressed.connect(func():
			_story_page = 1
			_render_story_page()
		)
		var skip0 := UIKit.button("SKIP TO THE MAP", UIKit.MUTED, false, Vector2(0, 30), 10)
		skip0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		skip0.pressed.connect(_story_skip_pressed)
		r0.add_child(skip0)
		next0.call_deferred("grab_focus")
	elif _story_page == 1:
		var v1: VBoxContainer = _make_modal_base(510, 246)
		v1.add_child(UIKit.label("MONDAY, 8:07 AM  //  HOMEROOM", 8, UIKit.GOLD, "pixel_bold"))
		v1.add_child(UIKit.label("THE NEW KID", 24, UIKit.INK, "ui_bold"))
		v1.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))
		v1.add_child(UIKit.label_wrapped("You have no friends, no status, and a locker with a shelf. Your homeroom teacher cannot remember your name. The Hall Monitor Corps runs these halls with clipboards and petty authority, and the big kids own everything else.", 11, UIKit.INK, "ui", 490))
		v1.add_child(UIKit.spacer(2))
		v1.add_child(UIKit.label_wrapped("But you do have a meterstick. And an idea.", 12, Color(1.0, 0.88, 0.5), "ui_bold", 490))
		v1.add_child(UIKit.spacer(4))
		var r1 := UIKit.hbox(6)
		v1.add_child(r1)
		var back1 := UIKit.button("←  BACK", UIKit.MUTED, false, Vector2(110, 30), 10)
		r1.add_child(back1)
		back1.pressed.connect(func():
			_story_page = 0
			_render_story_page()
		)
		var next1 := UIKit.button("NEXT  →", UIKit.GOLD, true, Vector2(0, 30), 12)
		next1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r1.add_child(next1)
		next1.pressed.connect(func():
			_story_page = 2
			_render_story_page()
		)
		next1.call_deferred("grab_focus")
	else:
		var v2: VBoxContainer = _make_modal_base(510, 272)
		v2.add_child(UIKit.label("PINECREST MIDDLE SCHOOL  //  THE PLAN", 8, UIKit.GOLD, "pixel_bold"))
		v2.add_child(UIKit.label("TAKE THE WHOLE SCHOOL", 24, UIKit.INK, "ui_bold"))
		v2.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))
		v2.add_child(UIKit.label_wrapped("Win fights. Take turf. Build a reputation. Recruit classmates with extremely specific problems. Equip better stuff. Climb on the desks if you have to.", 11, UIKit.INK, "ui", 490))
		v2.add_child(UIKit.label_wrapped("Take the whole campus, one hallway at a time — and find out what Principal Powers keeps writing down.", 11, Color(0.9, 0.92, 0.98), "ui", 490))
		v2.add_child(UIKit.label_wrapped("Jump with SPACE / RT. Double jump, wall jump, mantle ledges, air dash. Heelys are on L3.", 9, Color(0.75, 0.9, 1.0), "ui_semibold", 490))
		v2.add_child(UIKit.spacer(4))
		var row2 := UIKit.hbox(6)
		v2.add_child(row2)
		var go := UIKit.button("STEP INTO ROOM 1A  →", UIKit.GOLD, true, Vector2(220, 30), 13)
		go.pressed.connect(func():
			Game.set_flag("intro_seen", true)
			Game.save_game()
			_close_modal()
			selected = "rm101"
			_refresh_sidebar()
			deploy_requested.emit("rm101")
		)
		row2.add_child(go)
		var back2 := UIKit.button("NOT YET — SHOW ME THE MAP", UIKit.MUTED, false, Vector2(0, 30), 10)
		back2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		back2.pressed.connect(func():
			Game.set_flag("intro_seen", true)
			Game.save_game()
			_close_modal()
		)
		row2.add_child(back2)
		go.call_deferred("grab_focus")


func show_chapter_intro(grade_id: int) -> void:
	if _is_modal_open():
		return
	var g: Dictionary = GameData.grade(grade_id)
	if g.is_empty():
		return
	var v: VBoxContainer = _make_modal_base(470, 236)
	v.add_child(UIKit.label(str(g.get("chapter", "CHAPTER")), 10, UIKit.GOLD, "pixel_bold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label(str(g.get("title", "")), 28, UIKit.INK, "ui_bold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label(str(g.get("name", "")) + "  //  " + str(g.get("range", "")), 9, UIKit.TEAL, "pixel_bold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))
	v.add_child(UIKit.label_wrapped(str(g.get("desc", "")), 12, Color(0.9, 0.92, 0.98), "ui", 448))
	v.add_child(UIKit.spacer(4))
	var go := UIKit.button("BACK TO THE MAP", UIKit.GOLD, true, Vector2(200, 28), 12)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.pressed.connect(func():
		Game.set_flag("chapter_seen_%d" % grade_id, true)
		Game.save_game()
		_close_modal()
	)
	v.add_child(go)


# ------------------------------------------------------------------ drawing helper
func _txt(x: float, y_top: float, text: String, size: int, color: Color, font: Font, align: int = 0, shadow: bool = true) -> void:
	if text == "":
		return
	var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var dx: float = x
	if align == 1:
		dx = x - tw * 0.5
	elif align == 2:
		dx = x - tw
	if shadow:
		draw_string(font, Vector2(dx + 1.0, y_top + size + 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.02, 0.03, 0.06, 0.85 * color.a))
	draw_string(font, Vector2(dx, y_top + size), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
