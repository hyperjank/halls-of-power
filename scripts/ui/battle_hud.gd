class_name BattleHUD
extends CanvasLayer
## Custom-drawn tactical HUD (no Control-tree bloat): player vitals, XP, HYPE, snacks,
## objective tracker, territory control, boss bar, radar, combo counter, loot feed, wave
## banners and prompt lines. Designed at the game's internal 640x360 resolution.

var battle
var canvas: Control
var f_px: Font
var f_pxb: Font
var f_ui: Font
var f_uib: Font

var banner_title: String = ""
var banner_sub: String = ""
var banner_t: float = 0.0
var banner_dur: float = 0.0
var banner_color: Color = Color(1.0, 0.84, 0.36)
var banner_boss: bool = false

var message: String = ""
var message_color: Color = Color(1, 1, 1)
var message_t: float = 0.0
var feed: Array = []
var feed_max: int = 4
var hurt_t: float = 0.0
var gold_t: float = 0.0
var deny_t: float = 0.0
var hp_shake_t: float = 0.0
var last_hp: float = -1.0
var combo_pop: float = 0.0
var intro_t: float = 0.0


func setup(p_battle) -> void:
	battle = p_battle
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	f_px = Assets.font("pixel")
	f_pxb = Assets.font("pixel_bold")
	f_ui = Assets.font("ui_semibold")
	f_uib = Assets.font("ui_bold")
	canvas = Control.new()
	canvas.name = "HudCanvas"
	canvas.position = Vector2.ZERO
	canvas.size = Vector2(640, 360)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.draw.connect(_draw_hud)


func show_banner(title: String, subtitle: String, duration: float = 2.2, color: Color = Color(1.0, 0.84, 0.36), boss: bool = false) -> void:
	banner_title = title
	banner_sub = subtitle
	banner_dur = duration
	banner_t = duration
	banner_color = color
	banner_boss = boss


func show_intro(territory_name: String, chapter: String, desc: String, color: Color) -> void:
	show_banner(territory_name.to_upper(), chapter + "  //  " + desc, 3.2, color, true)


func game_message(text: String, color: Color = Color(1.0, 0.9, 0.7)) -> void:
	message = text
	message_color = color
	message_t = 2.4


func add_loot(item: Dictionary, info: Dictionary) -> void:
	var rname: String = str(GameData.rarity(str(item.get("rarity", "common"))).get("name", "Common")).to_upper()
	var slot_label: String = str(item.get("slot", "")).to_upper()
	var txt: String = "[%s %s] %s" % [rname, slot_label, str(item.get("name", "?"))]
	var col: Color = GameData.rarity_color(str(item.get("rarity", "common")))
	if bool(info.get("auto_equipped", false)):
		txt += "   EQUIPPED!"
	elif bool(info.get("upgrade", false)):
		var pct: float = 0.0
		if float(info.get("old_power", 0.0)) > 0.0:
			pct = (float(info.get("power", 0.0)) / float(info.get("old_power", 1.0)) - 1.0) * 100.0
		txt += "   UPGRADE +%d%%!" % int(round(maxf(pct, 0.0)))
	feed.push_front({"text": txt, "color": col, "t": 6.0})
	while feed.size() > feed_max:
		feed.pop_back()
	combo_pop = maxf(combo_pop, 0.4)


func quick_feed(text: String, color: Color = Color(1, 1, 1)) -> void:
	feed.push_front({"text": text, "color": color, "t": 4.5})
	while feed.size() > feed_max:
		feed.pop_back()


func hurt_flash() -> void:
	hurt_t = 0.45
	hp_shake_t = 0.25


func flash_gold() -> void:
	gold_t = 0.45


func deny_hype() -> void:
	deny_t = 0.45
	game_message("NOT ENOUGH HYPE", Color(1.0, 0.55, 0.45))


func _process(delta: float) -> void:
	banner_t = maxf(0.0, banner_t - delta)
	message_t = maxf(0.0, message_t - delta)
	hurt_t = maxf(0.0, hurt_t - delta)
	gold_t = maxf(0.0, gold_t - delta)
	deny_t = maxf(0.0, deny_t - delta)
	hp_shake_t = maxf(0.0, hp_shake_t - delta)
	combo_pop = maxf(0.0, combo_pop - delta)
	for f in feed:
		f["t"] = float(f["t"]) - delta
	while not feed.is_empty() and float(feed.back()["t"]) <= 0.0:
		feed.pop_back()
	if canvas != null:
		canvas.queue_redraw()


# ------------------------------------------------------------------ primitives
func _text(x: float, y_top: float, text: String, size: int, color: Color, font: Font = null, align: int = 0, width: float = -1.0, shadow: bool = true) -> void:
	if font == null:
		font = f_px
	if text == "":
		return
	var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var dx: float = x
	if align == 1:
		dx = x - tw * 0.5
	elif align == 2:
		dx = x - tw
	if shadow:
		var sc := Color(0.03, 0.04, 0.08, color.a * 0.9)
		canvas.draw_string(font, Vector2(dx + 1.0, y_top + size + 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, sc)
	canvas.draw_string(font, Vector2(dx, y_top + size), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _panel(x: float, y: float, w: float, h: float, bg: Color = Color(0.06, 0.08, 0.14, 0.82), border: Color = Color(0.95, 0.78, 0.36, 0.9)) -> void:
	canvas.draw_rect(Rect2(x, y, w, h), bg)
	canvas.draw_rect(Rect2(x, y, w, 1), border)
	canvas.draw_rect(Rect2(x, y + h - 1, w, 1), Color(border.r, border.g, border.b, border.a * 0.5))
	canvas.draw_rect(Rect2(x, y, 1, h), border)
	canvas.draw_rect(Rect2(x + w - 1, y, 1, h), Color(border.r, border.g, border.b, border.a * 0.5))


func _bar(x: float, y: float, w: float, h: float, frac: float, fill: Color, bg: Color = Color(0.12, 0.14, 0.2, 0.95), border: Color = Color(0.03, 0.04, 0.08, 0.9)) -> void:
	canvas.draw_rect(Rect2(x, y, w, h), bg)
	var fw: float = clampf(frac, 0.0, 1.0) * w
	if fw > 0.5:
		canvas.draw_rect(Rect2(x, y, fw, h), fill)
		canvas.draw_rect(Rect2(x, y, fw, maxf(1.0, h * 0.3)), Color(minf(1.0, fill.r * 1.25 + 0.1), minf(1.0, fill.g * 1.25 + 0.1), minf(1.0, fill.b * 1.25 + 0.1), 0.55))
	canvas.draw_rect(Rect2(x, y, w, 1), border)
	canvas.draw_rect(Rect2(x, y + h - 1, w, 1), border)
	canvas.draw_rect(Rect2(x, y, 1, h), border)
	canvas.draw_rect(Rect2(x + w - 1, y, 1, h), border)


# ------------------------------------------------------------------ draw
func _draw_hud() -> void:
	if battle == null or not is_instance_valid(battle.player):
		return
	var p = battle.player
	var W: float = 640.0
	var H: float = 360.0

	# full-screen feedback overlays
	if gold_t > 0.0:
		canvas.draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.82, 0.35, gold_t * 0.35))
	if hurt_t > 0.0:
		canvas.draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.15, 0.1, hurt_t * 0.38))
		canvas.draw_rect(Rect2(0, 0, W, 22), Color(1.0, 0.12, 0.08, hurt_t * 0.7))
		canvas.draw_rect(Rect2(0, H - 22, W, 22), Color(1.0, 0.12, 0.08, hurt_t * 0.7))
	var hp_frac: float = p.hp / maxf(1.0, p.max_hp)
	if hp_frac < 0.32 and not p.dead:
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.009)
		var a: float = (0.18 + pulse * 0.2) * (1.0 - hp_frac / 0.32)
		canvas.draw_rect(Rect2(0, 0, W, 16), Color(0.75, 0.05, 0.05, a))
		canvas.draw_rect(Rect2(0, H - 16, W, 16), Color(0.75, 0.05, 0.05, a))
		canvas.draw_rect(Rect2(0, 0, 16, H), Color(0.75, 0.05, 0.05, a))
		canvas.draw_rect(Rect2(W - 16, 0, 16, H), Color(0.75, 0.05, 0.05, a))

	# ---------------- enemy health indicators (world-anchored, drawn behind HUD panels)
	var cam: Camera3D = p.cam
	if cam != null and not cam.is_position_behind(p.global_position):
		var los_space: PhysicsDirectSpaceState3D = cam.get_world_3d().direct_space_state
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or e.dead:
				continue
			var ehp: float = float(e.hp)
			var emax: float = maxf(1.0, float(e.max_hp))
			var winding: bool = str(e.get("state")) in ["windup", "ability_windup"]
			var guarding: bool = str(e.get("role")) == "elite" and float(e.get("guard_broken_t")) <= 0.0
			if ehp >= emax - 0.5 and not winding and not guarding:
				continue
			var anchor: Vector3 = e.global_position + Vector3(0, 2.08 * float(e.model_scale), 0)
			if cam.is_position_behind(anchor):
				continue
			var los_q := PhysicsRayQueryParameters3D.create(cam.global_position, anchor, 1)
			if not los_space.intersect_ray(los_q).is_empty():
				continue
			var sp: Vector2 = cam.unproject_position(anchor)
			if sp.x < -30.0 or sp.x > W + 30.0 or sp.y < -10.0 or sp.y > H + 10.0:
				continue
			var is_boss: bool = bool(e.get("is_leader"))
			var bw: float = 58.0 if is_boss else 28.0
			var bh: float = 5.0 if is_boss else 4.0
			canvas.draw_rect(Rect2(sp.x - bw * 0.5 - 1.0, sp.y - bh - 2.0, bw + 2.0, bh + 2.0), Color(0.03, 0.04, 0.08, 0.88))
			canvas.draw_rect(Rect2(sp.x - bw * 0.5, sp.y - bh - 1.0, bw, bh), Color(0.2, 0.08, 0.09, 0.95))
			canvas.draw_rect(Rect2(sp.x - bw * 0.5, sp.y - bh - 1.0, bw * clampf(ehp / emax, 0.0, 1.0), bh), Color(1.0, 0.72, 0.28) if is_boss else Color(0.94, 0.3, 0.25))
			if is_boss:
				canvas.draw_rect(Rect2(sp.x - bw * 0.5, sp.y - bh - 1.0, bw, 1), Color(1.0, 0.92, 0.65, 0.75))
			if guarding:
				canvas.draw_rect(Rect2(sp.x - bw * 0.5 - 4.0, sp.y - bh - 2.0, 2.0, bh + 2.0), Color(0.55, 0.8, 1.0, 0.95))
			if winding:
				canvas.draw_rect(Rect2(sp.x - 2.0, sp.y - bh - 14.0, 4.0, 7.0), Color(1.0, 0.86, 0.3, 0.95))
				canvas.draw_rect(Rect2(sp.x - 2.0, sp.y - bh - 6.0, 4.0, 2.0), Color(1.0, 0.86, 0.3, 0.95))

	# ---------------- player panel
	_panel(8, 8, 206, 92)
	var pdark := Color(0.05, 0.07, 0.12, 0.9)
	canvas.draw_rect(Rect2(13, 13, 31, 31), Color(0.12, 0.15, 0.24, 1.0))
	canvas.draw_rect(Rect2(13, 13, 31, 31), Color(1.0, 0.82, 0.36, 0.95), false, 1.0)
	_text(28.5, 15, "LV", 6, Color(0.95, 0.8, 0.45), f_px, 1)
	_text(28.5, 22, str(int(p.stats.get("level", 1))), 15, Color(1, 1, 1), f_pxb, 1)
	_text(51, 11, "NEW KID", 9, Color(0.97, 0.95, 0.88), f_uib)
	# weapon miniature label right-aligned with rarity colour
	var wname: String = str(p.stats.get("weapon_name", "Bare Hands"))
	var wcol: Color = GameData.rarity_color(str(p.stats.get("weapon_rarity", "common")))
	_text(208, 14, wname.substr(0, 22), 7, wcol, f_ui, 2)
	# HP
	var hp_col: Color = Color(0.32, 0.86, 0.42)
	if hp_frac < 0.55:
		hp_col = Color(0.95, 0.78, 0.3)
	if hp_frac < 0.28:
		hp_col = Color(0.95, 0.32, 0.28)
	var hp_x: float = 51.0
	if hp_shake_t > 0.0:
		hp_x += randf_range(-1.5, 1.5)
	_bar(hp_x, 23, 151, 11, hp_frac, hp_col)
	_text(hp_x + 4, 24, "HP %d / %d" % [int(ceil(p.hp)), int(p.max_hp)], 7, Color(1, 1, 1), f_pxb)
	# XP
	var xp_frac: float = float(Game.xp()) / maxf(1.0, float(Game.xp_needed()))
	_bar(51, 37, 151, 4, xp_frac, Color(0.35, 0.78, 0.95), Color(0.1, 0.12, 0.18, 0.9))
	_text(51, 42, "XP %d / %d" % [int(Game.xp()), int(Game.xp_needed())], 6, Color(0.72, 0.88, 1.0), f_px)
	if Game.attr_points() > 0:
		var blink: bool = int(Time.get_ticks_msec() / 420.0) % 2 == 0
		_text(208, 42, "+%d ATTR PT  [TAB]" % Game.attr_points(), 6, Color(1.0, 0.85, 0.35, 1.0 if blink else 0.5), f_px, 2)
	# HYPE
	var cost: float = float(p.stats.get("special_cost", 50.0))
	var hype_frac: float = p.hype / maxf(1.0, float(p.stats.get("hype_max", 100.0)))
	var ready: bool = p.hype + 0.01 >= cost
	var hype_col: Color = Color(0.95, 0.74, 0.24) if ready else Color(0.6, 0.5, 0.35)
	if deny_t > 0.0:
		hype_col = Color(1.0, 0.35, 0.3).lerp(Color(1, 1, 1), 0.5 + 0.5 * sin(deny_t * 50.0))
	_bar(51, 55, 151, 8, hype_frac, hype_col)
	# cost notch on hype bar
	var notch_x: float = 51.0 + 151.0 * clampf(cost / maxf(1.0, float(p.stats.get("hype_max", 100.0))), 0.0, 1.0)
	canvas.draw_rect(Rect2(notch_x, 54, 2, 10), Color(1, 1, 1, 0.85))
	_text(55, 55, "HYPE", 6, Color(0.08, 0.06, 0.02, 0.9), f_pxb, 0, -1.0, false)
	if ready:
		var pu: float = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.012)
		_text(198, 55, "Q: STORM READY", 6, Color(1.0, 0.95, 0.65, pu), f_pxb, 2)
	else:
		_text(198, 55, "Q: STORM", 6, Color(0.92, 0.88, 0.78), f_pxb, 2)
	# snacks / stats line
	var snack_col: Color = Color(1.0, 0.72, 0.35) if p.snacks_left > 0 else Color(0.6, 0.6, 0.65)
	_text(51, 69, "SNACKS x%d  [R]" % p.snacks_left, 7, snack_col, f_pxb)
	_text(51, 80, "ATK %d   CRIT %d%%   ARMOR %d   SPEED %.1f" % [int(p.stats.weapon_damage), int(round(float(p.stats.crit) * 100.0)), int(p.stats.armor), float(p.stats.move_speed)], 6, Color(0.76, 0.8, 0.88), f_px)

	# ---------------- objective panel (top centre)
	var obj_x: float = 224.0
	var obj_w: float = 236.0
	var t_name: String = str(battle.territory.get("name", ""))
	var leader_data: Dictionary = battle.leader_data
	var leader_alive: bool = is_instance_valid(battle.leader_node) and not battle.leader_node.dead
	_panel(obj_x, 8, obj_w, 47, Color(0.06, 0.08, 0.14, 0.82), Color(0.95, 0.78, 0.36, 0.85))
	_text(obj_x + obj_w * 0.5, 11, "OBJECTIVE  //  " + t_name.to_upper(), 6, Color(0.96, 0.8, 0.42), f_px, 1)
	var obj_text: String = "CLEAR THE AREA"
	var is_war: bool = bool(battle.get("war_mode"))
	if is_war:
		if bool(battle.hq_unlocked):
			obj_text = "DEFEAT PRINCIPAL POWERS!"
		elif leader_alive:
			obj_text = "TAKE 5 BASES — BREAK THE PRINCIPAL'S SHIELD"
		else:
			obj_text = "TAKE THE SCHOOL"
	elif leader_alive:
		obj_text = "DEFEAT " + str(leader_data.get("name", "THE LEADER")).to_upper()
	elif battle.state == "between_waves":
		obj_text = "HOLD THE HALL..."
	else:
		obj_text = "DEFEAT ALL " + str(battle.faction_short).to_upper()
	_text(obj_x + obj_w * 0.5, 19, obj_text, 8, Color(0.96, 0.95, 0.88), f_ui, 1)
	# control bar with faction vs player colours
	var cfrac: float = clampf(float(battle.control_pct), 0.0, 1.0)
	var fac_col: Color = battle.faction_color
	_bar(obj_x + 8, 32, obj_w - 16, 9, cfrac, Color(0.3, 0.88, 0.62))
	canvas.draw_rect(Rect2(obj_x + 8 + (obj_w - 16) * (1.0 - cfrac), 32, (obj_w - 16) * (1.0 - cfrac), 9), Color(fac_col.r, fac_col.g, fac_col.b, 0.55))
	var arrow_txt: String = ">>" if float(battle.get("war_momentum")) >= 0.04 else ("<<" if float(battle.get("war_momentum")) <= -0.04 else "--")
	_text(obj_x + obj_w * 0.5, 32, (("FRONTLINE %s  %d%%" % [arrow_txt, int(round(cfrac * 100.0))]) if is_war else ("TERRITORY CONTROL  %d%%" % int(round(cfrac * 100.0)))), 7, Color(1, 1, 1), f_pxb, 1)
	if is_war:
		var bases: Array = battle.get("war_bases") if battle.get("war_bases") != null else []
		var pip_x: float = obj_x + 8.0
		var pip_y: float = 42.0
		for bi in range(bases.size()):
			var bb = bases[bi]
			var pc: Color = Color(0.35, 0.66, 1.0) if str(bb.owner) == "player" else Color(0.92, 0.32, 0.28)
			canvas.draw_rect(Rect2(pip_x + bi * 15.0, pip_y, 12.0, 8.0), pc, true)
			canvas.draw_rect(Rect2(pip_x + bi * 15.0, pip_y, 12.0, 8.0), Color(1, 1, 1, 0.75), false, 1.0)
			var cap = bb.get("captain_node")
			if is_instance_valid(cap) and not cap.dead:
				var chp: float = clampf(float(cap.hp) / maxf(1.0, float(cap.max_hp)), 0.0, 1.0)
				canvas.draw_rect(Rect2(pip_x + bi * 15.0, pip_y + 9.0, 12.0 * chp, 2.0), Color(1.0, 0.9, 0.45), true)
		_text(pip_x + bases.size() * 15.0 + 6.0, 42, "FRONT: %s   ARMY %d   KILLS %d" % [str(battle.get("war_frontline_name")).to_upper(), battle.enemies_alive(), battle.kills], 6, Color(0.82, 0.86, 0.92), f_px)
	else:
		var sps: Array = battle.get("skirmish_points") if battle.get("skirmish_points") != null else []
		var sx: float = obj_x + 8.0
		for si in range(mini(2, sps.size())):
			var sp = sps[si]
			var pc2: Color = Color(0.3, 0.95, 0.82) if str(sp.owner) == "player" else Color(0.95, 0.36, 0.3)
			canvas.draw_rect(Rect2(sx + si * 23.0, 42.0, 20.0, 9.0), pc2, true)
			canvas.draw_rect(Rect2(sx + si * 23.0, 42.0, 20.0, 9.0), Color(1, 1, 1, 0.8), false, 1.0)
			_text(sx + si * 23.0 + 10.0, 42.0, str(sp.label), 6, Color(0.05, 0.07, 0.1), f_pxb, 1)
		_text(obj_x + 58.0, 43, "WAVE %d/%d   FOES %d   KILLS %d" % [battle.wave_index + 1 if battle.wave_index < battle.wave_count else battle.wave_count, battle.wave_count, battle.enemies_alive(), battle.kills], 6, Color(0.8, 0.84, 0.9), f_px)

	# ---------------- boss bar
	if leader_alive:
		var leader = battle.leader_node
		var lb_x: float = 224.0
		var lb_w: float = 236.0
		_panel(lb_x, 58, lb_w, 25, Color(0.14, 0.05, 0.07, 0.86), Color(0.95, 0.36, 0.3, 0.9))
		_text(lb_x + 6, 60, str(leader_data.get("name", "LEADER")).to_upper(), 7, Color(1.0, 0.9, 0.82), f_pxb)
		_text(lb_x + lb_w - 6, 60, "BOSS  LV %d" % int(battle.level), 6, Color(1.0, 0.55, 0.42), f_pxb, 2)
		var lf: float = leader.hp / maxf(1.0, leader.max_hp)
		_bar(lb_x + 6, 71, lb_w - 12, 8, lf, Color(0.88, 0.25, 0.24), Color(0.16, 0.07, 0.09, 0.95))
		_text(lb_x + lb_w * 0.5, 71, "%d / %d" % [int(ceil(leader.hp)), int(leader.max_hp)], 6, Color(1, 1, 1), f_pxb, 1)

	# ---------------- radar (top right)
	var rx: float = 552.0
	var ry: float = 8.0
	var rw: float = 80.0
	var rh: float = 80.0
	_panel(rx, ry, rw, rh, Color(0.05, 0.08, 0.12, 0.86), Color(0.55, 0.8, 0.9, 0.8))
	canvas.draw_rect(Rect2(rx + 4, ry + 4, rw - 8, rh - 8), Color(0.09, 0.16, 0.2, 0.95))
	# radar grid cross
	canvas.draw_rect(Rect2(rx + rw * 0.5, ry + 4, 1, rh - 8), Color(0.3, 0.45, 0.5, 0.45))
	canvas.draw_rect(Rect2(rx + 4, ry + rh * 0.5, rw - 8, 1), Color(0.3, 0.45, 0.5, 0.45))
	var b: Rect2 = battle.arena_bounds
	var inner := Rect2(rx + 5, ry + 5, rw - 10, rh - 10)
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var ep: Vector2 = _radar_pos(e.global_position, b, inner)
		if e.get("is_leader"):
			canvas.draw_circle(ep, 3.2, Color(1.0, 0.3, 0.25))
			canvas.draw_arc(ep, 4.6, 0, TAU, 10, Color(1.0, 0.85, 0.4), 1.0)
		else:
			canvas.draw_circle(ep, 1.8, Color(1.0, 0.45, 0.35))
	for a in get_tree().get_nodes_in_group("allies"):
		if not is_instance_valid(a) or a.dead or a.get("downed") == true:
			continue
		var ap: Vector2 = _radar_pos(a.global_position, b, inner)
		canvas.draw_circle(ap, 2.2, Color(0.35, 0.9, 1.0))
	for lp in get_tree().get_nodes_in_group("loot"):
		if is_instance_valid(lp):
			var lpp: Vector2 = _radar_pos(lp.global_position, b, inner)
			canvas.draw_circle(lpp, 1.4, Color(1.0, 0.88, 0.35))
	var pp: Vector2 = _radar_pos(p.global_position, b, inner)
	canvas.draw_circle(pp, 3.2, Color(1, 1, 1))
	var fdir: Vector3 = p.forward()
	var f2: Vector2 = Vector2(fdir.x, fdir.z) * 6.0
	canvas.draw_line(pp, pp + f2, Color(1, 1, 1), 1.5)
	_text(rx + rw * 0.5, ry + rh - 9, "PINECREST", 5, Color(0.75, 0.9, 0.95, 0.8), f_px, 1)

	# ---------------- combo counter (right side)
	if battle.combo_count >= 3 and battle.combo_timer > 0.0:
		var alpha: float = clampf(battle.combo_timer / 0.5, 0.0, 1.0)
		var pop: float = 1.0 + combo_pop * 0.5
		var cc: int = battle.combo_count
		var rank: String = "NICE"
		var rcol: Color = Color(0.9, 0.95, 1.0)
		if cc >= 50:
			rank = "HALL-SHAKING!"
			rcol = Color(1.0, 0.45, 0.85)
		elif cc >= 30:
			rank = "LEGENDARY!"
			rcol = Color(1.0, 0.72, 0.25)
		elif cc >= 15:
			rank = "BRUTAL!"
			rcol = Color(1.0, 0.55, 0.3)
		elif cc >= 8:
			rank = "SAVAGE!"
			rcol = Color(1.0, 0.84, 0.36)
		_text(632, 112, str(cc), int(round(30 * pop)), Color(rcol.r, rcol.g, rcol.b, alpha), f_pxb, 2)
		_text(632, 146, "HIT COMBO", 7, Color(1.0, 0.95, 0.85, alpha), f_pxb, 2)
		_text(632, 155, rank, 9, Color(1.0, 0.85, 0.4, alpha), f_uib, 2)
		# combo timer bar
		_bar(566, 167, 66, 3, clampf(battle.combo_timer / 2.4, 0.0, 1.0), Color(1.0, 0.78, 0.3, alpha), Color(0.1, 0.1, 0.14, 0.8))

	# ---------------- loot / event feed (left)
	var fy: float = 104.0
	for f in feed:
		var fa: float = clampf(float(f["t"]) / 0.8, 0.0, 1.0)
		var tc: Color = f["color"]
		var txt: String = str(f["text"])
		var tw: float = f_ui.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		canvas.draw_rect(Rect2(8, fy, minf(360.0, tw + 16), 14), Color(0.05, 0.07, 0.12, 0.72 * fa))
		canvas.draw_rect(Rect2(8, fy, 2, 14), Color(tc.r, tc.g, tc.b, fa))
		canvas.draw_string(f_ui, Vector2(14, fy + 11), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(tc.r * 0.55 + 0.45, tc.g * 0.55 + 0.45, tc.b * 0.55 + 0.45, fa))
		fy += 17.0

	# ---------------- wave banner
	if banner_t > 0.0 and banner_dur > 0.0:
		var bt: float = banner_dur - banner_t
		var ba_in: float = clampf(bt / 0.22, 0.0, 1.0)
		var ba_out: float = clampf(banner_t / 0.35, 0.0, 1.0)
		var ba: float = ba_in * ba_out
		var bw: float = 380.0
		var bx: float = (W - bw) * 0.5
		var by: float = 86.0 - (1.0 - ba_in) * 10.0
		if banner_boss:
			bw = 440.0
			bx = (W - bw) * 0.5
			by = 84.0
		canvas.draw_rect(Rect2(bx, by, bw, 48), Color(0.05, 0.06, 0.11, 0.9 * ba))
		canvas.draw_rect(Rect2(bx, by, bw, 2), Color(banner_color.r, banner_color.g, banner_color.b, ba))
		canvas.draw_rect(Rect2(bx, by + 46, bw, 2), Color(banner_color.r, banner_color.g, banner_color.b, ba * 0.6))
		canvas.draw_rect(Rect2(bx, by, 3, 48), Color(banner_color.r, banner_color.g, banner_color.b, ba))
		canvas.draw_rect(Rect2(bx + bw - 3, by, 3, 48), Color(banner_color.r, banner_color.g, banner_color.b, ba))
		_text(W * 0.5 + 1, by + 7 + 1, banner_title, 15 if banner_boss else 13, Color(0, 0, 0, ba * 0.75), f_uib, 1, -1.0, false)
		_text(W * 0.5, by + 7, banner_title, 15 if banner_boss else 13, Color(banner_color.r, banner_color.g, banner_color.b, ba), f_uib, 1)
		# subtitle may be long: shrink to fit
		var sub_size: int = 7
		var sw: float = f_ui.get_string_size(banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size).x
		if sw > bw - 28.0:
			sub_size = 6
		_text(W * 0.5, by + 28, banner_sub, sub_size, Color(0.94, 0.93, 0.88, ba), f_ui, 1)

	# ---------------- centre message
	if message_t > 0.0:
		var ma: float = clampf(message_t / 0.4, 0.0, 1.0)
		_text(W * 0.5, 228, message, 10, Color(message_color.r, message_color.g, message_color.b, ma), f_pxb, 1)

	# ---------------- loot prompt (bottom centre)
	var prompt: Dictionary = battle.get_nearest_loot_prompt()
	if not prompt.is_empty():
		var ptxt: String = str(prompt.get("text", ""))
		var pcol: Color = prompt.get("color", Color(1, 1, 1))
		var ptw: float = f_pxb.get_string_size(ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var px: float = (W - ptw) * 0.5
		canvas.draw_rect(Rect2(px - 8, 306, ptw + 16, 16), Color(0.05, 0.07, 0.12, 0.82))
		canvas.draw_rect(Rect2(px - 8, 306, ptw + 16, 1), Color(pcol.r, pcol.g, pcol.b, 0.85))
		_text(W * 0.5, 308, ptxt, 8, pcol, f_pxb, 1)

	# ---------------- hint line
	_text(10, 348, "WASD MOVE  SPACE/A JUMP  SHIFT/LT SPRINT  C/B DASH  V/L3 HEELYS  LMB/RT LIGHT  RMB/X HEAVY(AIR=SLAM)  Q/Y STORM", 6, Color(0.9, 0.92, 0.96, 0.6), f_px)

	# ---------------- wave-clear / intro help (bottom-right)
	if battle.autoplay:
		_text(632, 338, "AUTOPLAY DEMO", 6, Color(1.0, 0.8, 0.4, 0.7), f_px, 2)


func _radar_pos(world: Vector3, bounds: Rect2, inner: Rect2) -> Vector2:
	var nx: float = clampf((world.x - bounds.position.x) / maxf(bounds.size.x, 0.01), 0.0, 1.0)
	var nz: float = clampf((world.z - bounds.position.y) / maxf(bounds.size.y, 0.01), 0.0, 1.0)
	return Vector2(inner.position.x + nx * inner.size.x, inner.position.y + nz * inner.size.y)
