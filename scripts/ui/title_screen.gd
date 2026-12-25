class_name TitleScreen
extends Control
## Title screen overlay. The 3D diorama behind it is built by Main; this layer paints the
## gradient/title art and hosts the menu buttons plus the "How to Play" card.

signal new_game_requested
signal continue_game_requested
signal ng_plus_requested
signal medals_requested
signal settings_requested
signal quit_requested

var f_px: Font
var f_pxb: Font
var f_ui: Font
var f_uib: Font
var btn_new: Button
var btn_continue: Button
var btn_ng: Button
var btn_medals: Button
var btn_settings: Button
var btn_help: Button
var btn_quit: Button
var btn_update: Button
var help_layer: Control
var _help_close: Button = null
var _t: float = 0.0
var _summary: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP
	f_px = Assets.font("pixel")
	f_pxb = Assets.font("pixel_bold")
	f_ui = Assets.font("ui_semibold")
	f_uib = Assets.font("ui_bold")
	_build_buttons()
	_build_help()
	refresh()


func _build_buttons() -> void:
	var x: float = 34.0
	btn_new = UIKit.button("NEW CAMPAIGN", UIKit.GOLD, true, Vector2(208, 32), 13)
	btn_new.position = Vector2(x, 218)
	add_child(btn_new)
	btn_new.pressed.connect(func(): new_game_requested.emit())

	btn_continue = UIKit.button("CONTINUE", UIKit.TEAL, false, Vector2(208, 30), 12)
	btn_continue.position = Vector2(x, 255)
	add_child(btn_continue)
	btn_continue.pressed.connect(func():
		if not btn_continue.disabled:
			continue_game_requested.emit()
	)

	btn_ng = UIKit.button("NEW GAME+", Color(0.88, 0.55, 0.95), false, Vector2(150, 32), 11)
	btn_ng.position = Vector2(x + 224, 218)
	btn_ng.visible = false
	add_child(btn_ng)
	btn_ng.pressed.connect(func(): ng_plus_requested.emit())
	btn_medals = UIKit.button("MEDAL GALLERY", UIKit.TEAL, false, Vector2(150, 30), 10)
	btn_medals.position = Vector2(x + 224, 255)
	add_child(btn_medals)
	btn_medals.pressed.connect(func(): medals_requested.emit())
	btn_settings = UIKit.button("SETTINGS", UIKit.MUTED, false, Vector2(150, 26), 10)
	btn_settings.position = Vector2(x + 224, 288)
	add_child(btn_settings)
	btn_settings.pressed.connect(func(): settings_requested.emit())
	btn_help = UIKit.button("HOW TO PLAY", UIKit.GOLD_SOFT, false, Vector2(208, 27), 11)
	btn_help.position = Vector2(x, 290)
	add_child(btn_help)
	btn_help.pressed.connect(_show_help)

	btn_quit = UIKit.button("QUIT TO DESKTOP", UIKit.MUTED, false, Vector2(208, 24), 10)
	btn_quit.position = Vector2(x, 322)
	add_child(btn_quit)
	btn_quit.pressed.connect(func(): quit_requested.emit())

	btn_update = UIKit.button("UPDATE AVAILABLE", UIKit.TEAL, true, Vector2(208, 24), 10)
	btn_update.position = Vector2(x, 190)
	btn_update.visible = false
	add_child(btn_update)
	btn_update.pressed.connect(func():
		if Updater != null:
			Updater.open_update()
	)
	if Updater != null:
		Updater.update_available.connect(_on_update_available)
		if Updater.available:
			_on_update_available(Updater.latest_tag, Updater.download_url)


func _on_update_available(tag: String, _url: String) -> void:
	if btn_update == null:
		return
	btn_update.text = "UPDATE %s — TAP TO GET IT" % tag.to_upper()
	btn_update.visible = true


func refresh() -> void:
	_summary = Game.peek_save_summary()
	if _summary.is_empty():
		btn_continue.text = "CONTINUE  —  NO SAVE YET"
		btn_continue.disabled = true
	else:
		btn_continue.text = "CONTINUE  —  LV %d  //  %d/%d TERRITORIES" % [int(_summary.get("level", 1)), int(_summary.get("owned", 0)), Game.total_territories()]
		btn_continue.disabled = false
	if btn_ng != null:
		btn_ng.visible = Game.campaign_complete()
		if btn_ng.visible:
			btn_ng.text = "NEW GAME+  %d" % (int(Game.state.get("ng_plus", 0)) + 1)
	queue_redraw()
	_ensure_focus.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var W: float = 640.0
	var H: float = 360.0
	# left-side readability gradient over the diorama
	for i in range(12):
		var w: float = 60.0
		var a: float = 0.86 * (1.0 - float(i) / 12.0)
		draw_rect(Rect2(i * w, 0, w, H), Color(0.03, 0.045, 0.09, a))
	draw_rect(Rect2(0, 0, W, 26), Color(0.03, 0.045, 0.09, 0.6))
	draw_rect(Rect2(0, H - 28, W, 28), Color(0.03, 0.045, 0.09, 0.75))
	# decorative diagonal stripes bottom-left
	for i in range(5):
		draw_line(Vector2(18 + i * 12, 212), Vector2(18 + i * 12 - 40, 62), Color(1.0, 0.82, 0.25, 0.10), 3.0)
	# top tag line
	_txt(34, 24, "PINECREST MIDDLE SCHOOL  //  EST. 1987", 8, Color(0.98, 0.84, 0.45, 0.95), f_pxb)
	draw_rect(Rect2(34, 38, 300, 1), Color(0.98, 0.84, 0.45, 0.5))
	# logo
	var pulse: float = 0.5 + 0.5 * sin(_t * 2.2)
	_txt(30, 52, "HALLS", 66, Color(1.0, 0.8, 0.22), f_uib, 3, 3)
	# cyan shadow slice under HALLS
	_txt(30, 56, "HALLS", 66, Color(0.20, 0.80, 0.82), f_uib, 0, 0)
	_txt(30 + 1, 53, "HALLS", 66, Color(1.0, 0.82, 0.26), f_uib, 1.0, 1.0)
	_txt(35, 117, "OF", 32, Color(0.20, 0.84, 0.82), f_uib, 2, 2)
	_txt(35, 121, "OF", 32, Color(0.20, 0.84, 0.82), f_uib, 0, 0)
	_txt(100, 111, "POWER", 48, Color(0.96, 0.96, 0.92), f_uib, 3, 3)
	_txt(100, 115, "POWER", 48, Color(0.96, 0.96, 0.92), f_uib, 0, 0)
	# accent bars
	draw_rect(Rect2(35, 176, 66, 4), Color(0.92, 0.26, 0.24))
	draw_rect(Rect2(105, 176, 20, 4), Color(1.0, 0.82, 0.25, 0.6 + 0.4 * pulse))
	_txt(35, 187, "START AS A NOBODY. OWN THE WHOLE SCHOOL.", 8, Color(0.98, 0.93, 0.8), f_pxb)
	_txt(35, 200, "A late-PS1 schoolyard brawler  ×  loot-driven buildcraft  ×  campus conquest", 8, Color(0.72, 0.78, 0.9), f_ui)
	# footer
	var ver: String = str(ProjectSettings.get_setting("application/config/version", "dev"))
	var plat: String = OS.get_name().to_upper()
	_txt(12, 345, "V%s  //  %s  //  WASD+MOUSE / PAD: A LIGHT / X HEAVY / Y STORM" % [ver, plat], 6, Color(0.86, 0.9, 1.0, 0.95), f_px)
	_txt(628, 345, "NOBODY IMPORTANT", 6, Color(1.0, 0.82, 0.3, 0.75), f_px, 0, 0)
	# right-lower corner: "your first day" tag
	draw_rect(Rect2(492, 322, 132, 22), Color(0.04, 0.06, 0.11, 0.72))
	draw_rect(Rect2(492, 322, 3, 22), Color(1.0, 0.82, 0.25, 0.9))
	_txt(500, 327, "FIRST DAY?  ROOM 1A.", 7, Color(0.96, 0.92, 0.8), f_pxb)


func _txt(x: float, y_top: float, text: String, size: int, color: Color, font: Font, sx: float = 0.0, sy: float = 0.0) -> void:
	draw_string(font, Vector2(x + sx, y_top + size + sy), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


# ------------------------------------------------------------------ help overlay
func _build_help() -> void:
	help_layer = Control.new()
	help_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	help_layer.size = Vector2(640, 360)
	help_layer.visible = false
	help_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(help_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.82)
	UIKit.full_rect(dim)
	help_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.panel_style(UIKit.GOLD, UIKit.PANEL, 1, 12))
	panel.position = Vector2(70, 34)
	panel.size = Vector2(500, 292)
	help_layer.add_child(panel)
	var v := UIKit.vbox(5)
	panel.add_child(v)
	v.add_child(UIKit.label("HOW TO PLAY", 19, UIKit.GOLD, "ui_bold"))
	v.add_child(UIKit.label("You are the new kid at Pinecrest Middle School. Win fights, take territory, build a reputation, and become the reason the principal retires.", 9, UIKit.MUTED, "ui"))
	v.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))
	var cols := UIKit.hbox(14)
	v.add_child(cols)
	var left := UIKit.vbox(3)
	left.custom_minimum_size.x = 232
	cols.add_child(left)
	left.add_child(UIKit.label("CONTROLS  //  HALLWAY COMBAT", 9, UIKit.TEAL, "pixel_bold"))
	for line in [
		"WASD  move     MOUSE  camera     WHEEL  zoom",
		"SPACE / A  jump / double jump / wall jump / auto-mantle",
		"SHIFT / LT  sprint     C / B  dash     RT  basic attack     X  heavy",
		"V  HEELYS (roll stance + wheels; C dash = tackle)",
		"LMB / RT  light combo (chain 3 swings)",
		"RMB / X  heavy (in the air: ground SLAM!)",
		"Y / Q  HALL STORM special — spends 60 HYPE",
		"R  eat a snack     E  pick up nearby loot",
		"TAB / I  gear, loot & permanent record     ESC  pause"
	]:
		left.add_child(UIKit.label(line, 8, UIKit.INK, "ui"))
	left.add_child(UIKit.label("Hit enemies to build HYPE. Heavy attacks stagger. Red rings and lanes are leader attacks — move out!", 8, UIKit.MUTED, "ui"))
	var right := UIKit.vbox(3)
	right.custom_minimum_size.x = 220
	cols.add_child(right)
	right.add_child(UIKit.label("THE CONQUEST LOOP", 9, UIKit.TEAL, "pixel_bold"))
	for line in [
		"1. Pick an open territory on the school map.",
		"2. Beat the waves, then the named leader.",
		"3. Collect loot; equip upgrades in TAB.",
		"4. Spend attribute points (+2 per level).",
		"5. Capture the territory for a permanent bonus and a new path forward."
	]:
		var l := UIKit.label_wrapped(line, 8, UIKit.INK, "ui", 214)
		right.add_child(l)
	right.add_child(UIKit.label("RARITY", 9, UIKit.GOLD, "pixel_bold"))
	var rr := UIKit.hbox(6)
	right.add_child(rr)
	for r in ["common", "uncommon", "rare", "epic", "legendary"]:
		rr.add_child(UIKit.label(str(r).to_upper(), 7, GameData.rarity_color(r), "pixel_bold"))
	right.add_child(UIKit.label_wrapped("Your weapon changes your reach, speed, damage, crit and special. A new weapon should change how you fight.", 8, UIKit.MUTED, "ui", 214))
	v.add_child(UIKit.spacer(2))
	var bottom := UIKit.hbox(6)
	v.add_child(bottom)
	var close := UIKit.button("GOT IT — LET'S GO", UIKit.GOLD, true, Vector2(190, 26), 11)
	_help_close = close
	close.pressed.connect(_hide_help)
	bottom.add_child(close)


func _show_help() -> void:
	help_layer.visible = true
	help_layer.move_to_front()
	if _help_close != null and is_instance_valid(_help_close):
		_help_close.call_deferred("grab_focus")


func _hide_help() -> void:
	help_layer.visible = false
	if btn_new != null and is_instance_valid(btn_new):
		btn_new.call_deferred("grab_focus")


func _ensure_focus() -> void:
	if not visible or (help_layer != null and help_layer.visible):
		return
	var fo: Control = get_viewport().gui_get_focus_owner()
	if fo != null and is_instance_valid(fo) and is_ancestor_of(fo):
		return
	var cand: Button = btn_new
	if btn_new == null or btn_new.disabled:
		cand = btn_continue if (btn_continue != null and not btn_continue.disabled) else btn_new
	if cand != null and is_instance_valid(cand):
		cand.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if help_layer != null and help_layer.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_hide_help()
