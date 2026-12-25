class_name CrewUI
extends Control
## THE CREW overlay: roster of classmates with personality, a passive perk, a field-gear gift
## and an ACTIVE/BENCH toggle. Up to 5 active; their perks feed Game.get_bonuses().

signal closed

const COL_L: float = 228.0
const DEFAULT_NOTE := "ACTIVE classmates bring their perk + gifted gear into battle  •  extra squad slots fill with walk-ons  •  C or ESC closes"

var f_px: Font
var f_pxb: Font
var f_ui: Font
var f_uib: Font
var f_uis: Font
var list_box: VBoxContainer
var detail_box: VBoxContainer
var money_label: Label
var footer_note: Label
var _selected_id: String = "milo"


func _ready() -> void:
	UIKit.full_rect(self)
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	f_px = Assets.font("pixel")
	f_pxb = Assets.font("pixel_bold")
	f_ui = Assets.font("ui")
	f_uib = Assets.font("ui_bold")
	f_uis = Assets.font("ui_semibold")
	_build()
	visible = false


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.86)
	UIKit.full_rect(dim)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.panel_style(UIKit.GOLD, UIKit.PANEL, 1, 8))
	panel.position = Vector2(4, 4)
	panel.size = Vector2(632, 352)
	add_child(panel)
	var root := UIKit.vbox(4)
	panel.add_child(root)
	var header := UIKit.hbox(6)
	root.add_child(header)
	header.add_child(UIKit.label("THE CREW  //  WHO'S GOT YOUR BACK", 14, UIKit.GOLD, "ui_bold"))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	money_label = UIKit.label("LUNCH $0", 8, UIKit.GREEN, "pixel_bold")
	money_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(money_label)
	var close_btn := UIKit.button("CLOSE ✕", UIKit.GOLD_SOFT, false, Vector2(68, 22), 9)
	close_btn.pressed.connect(func(): closed.emit())
	header.add_child(close_btn)
	root.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))

	var cols := UIKit.hbox(8)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)
	var left_panel := PanelContainer.new()
	left_panel.add_theme_stylebox_override("panel", UIKit.sb(Color(0.065, 0.095, 0.16, 0.95), Color(0.28, 0.36, 0.52, 0.7), 1, 6))
	left_panel.custom_minimum_size.x = COL_L
	cols.add_child(left_panel)
	list_box = UIKit.vbox(2)
	left_panel.add_child(list_box)

	var right_panel := PanelContainer.new()
	right_panel.add_theme_stylebox_override("panel", UIKit.sb(Color(0.075, 0.105, 0.18, 0.95), Color(0.95, 0.78, 0.36, 0.65), 1, 6))
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right_panel)
	detail_box = UIKit.vbox(4)
	right_panel.add_child(detail_box)

	footer_note = UIKit.label(DEFAULT_NOTE, 7, UIKit.MUTED, "ui")
	root.add_child(footer_note)


func open() -> void:
	visible = true
	_set_notice("")
	if _selected_id == "" or GameData.companion(_selected_id).is_empty():
		_selected_id = "milo"
	refresh()


func refresh() -> void:
	if not visible:
		return
	if money_label != null:
		money_label.text = "LUNCH $%d" % Game.money()
	_build_list()
	_refresh_detail()
	_restore_focus.call_deferred()


func _restore_focus() -> void:
	if not visible:
		return
	for ch in list_box.get_children():
		if ch is Button and ch.has_meta("cid") and str(ch.get_meta("cid")) == _selected_id:
			ch.grab_focus()
			return


func _set_notice(text: String) -> void:
	if footer_note == null:
		return
	if text == "":
		footer_note.text = DEFAULT_NOTE
		footer_note.add_theme_color_override("font_color", UIKit.MUTED)
	else:
		footer_note.text = text
		footer_note.add_theme_color_override("font_color", UIKit.GOLD)


func _unlock_label(c: Dictionary) -> String:
	var u: String = str(c.get("unlock", "start"))
	if u == "start":
		return "Starts on your side"
	var t: Dictionary = GameData.territory(u)
	return "Capture %s to recruit" % str(t.get("name", u))


func _build_list() -> void:
	_clear(list_box)
	list_box.add_child(UIKit.label("CLASSMATES  (%d active / %d)" % [Game.active_companions().size(), Game.CREW_CAP], 7, UIKit.TEAL, "pixel_bold"))
	var active_ids: Array = []
	for a in Game.active_companions():
		active_ids.append(str(a.get("id", "")))
	for c in GameData.companions_list:
		var cid: String = str(c.get("id", ""))
		var unlocked: bool = Game.companion_unlocked(cid)
		var active: bool = active_ids.has(cid)
		var sel: bool = cid == _selected_id
		var b := Button.new()
		b.focus_mode = Control.FOCUS_ALL
		b.set_meta("cid", cid)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.custom_minimum_size = Vector2(COL_L - 16, 38)
		var bg := Color(0.16, 0.21, 0.33, 0.95) if sel else Color(0.08, 0.11, 0.19, 0.9)
		var br := UIKit.GOLD if sel else Color(0.24, 0.3, 0.44, 0.6)
		b.add_theme_stylebox_override("normal", UIKit.sb(bg, br, 1, 4))
		b.add_theme_stylebox_override("hover", UIKit.sb(Color(0.14, 0.2, 0.32, 0.98), UIKit.TEAL, 1, 4))
		b.add_theme_stylebox_override("pressed", UIKit.sb(Color(0.2, 0.26, 0.4, 1.0), UIKit.GOLD, 1, 4))
		b.add_theme_stylebox_override("focus", UIKit.sb(Color(0.2, 0.26, 0.4, 1.0), UIKit.GOLD, 2, 4))
		var v := UIKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.position = Vector2(6, 3)
		v.size = Vector2(COL_L - 28, 32)
		var ccol: Color = Color(str(c.get("color", "#ffffff"))) if unlocked else UIKit.DIM
		var nl := UIKit.label(str(c.get("name", "?")), 11, ccol, "ui_bold")
		nl.clip_text = true
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(nl)
		var status: String = "LOCKED" if not unlocked else ("ACTIVE  ★" if active else "available")
		var scol: Color = UIKit.DIM if not unlocked else (UIKit.GREEN if active else UIKit.MUTED)
		var sl := UIKit.label("%s  //  %s" % [str(c.get("role", "Classmate")), status], 6, scol, "pixel_bold")
		sl.clip_text = true
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(sl)
		b.add_child(v)
		b.pressed.connect(func():
			Audio.play_ui_click()
			_selected_id = cid
			refresh()
		)
		b.mouse_entered.connect(func(): Audio.play_ui_hover())
		list_box.add_child(b)


func _refresh_detail() -> void:
	_clear(detail_box)
	var c: Dictionary = GameData.companion(_selected_id)
	if c.is_empty():
		detail_box.add_child(UIKit.label("SELECT A CLASSMATE", 10, UIKit.MUTED, "pixel_bold"))
		return
	var cid: String = str(c.get("id", ""))
	var unlocked: bool = Game.companion_unlocked(cid)
	var active_ids: Array = []
	for a in Game.active_companions():
		active_ids.append(str(a.get("id", "")))
	var active: bool = active_ids.has(cid)
	var ccol: Color = Color(str(c.get("color", "#ffffff"))) if unlocked else UIKit.DIM

	var ds := ScrollContainer.new()
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ds.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	ds.custom_minimum_size = Vector2(330, 100)
	detail_box.add_child(ds)
	var body := UIKit.vbox(3)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.custom_minimum_size.x = 342
	ds.add_child(body)

	var top := UIKit.hbox(6)
	body.add_child(top)
	var stat_txt: String = "LOCKED" if not unlocked else ("ACTIVE COMPANION" if active else "BENCHED")
	var stat_col: Color = UIKit.DIM if not unlocked else (UIKit.GREEN if active else UIKit.MUTED)
	var st_lbl := UIKit.label(stat_txt, 7, stat_col, "pixel_bold")
	st_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(st_lbl)
	top.add_child(UIKit.label("%d / %d ACTIVE" % [active_ids.size(), Game.CREW_CAP], 7, UIKit.MUTED, "pixel_bold"))

	var nm := UIKit.label(str(c.get("name", "?")), 18, ccol.lerp(Color(1, 1, 1), 0.12), "ui_bold")
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(nm)
	body.add_child(UIKit.label(str(c.get("role", "Classmate")), 9, UIKit.TEAL, "ui_semibold"))
	var tagl := UIKit.label_wrapped(str(c.get("tagline", "")), 10, Color(0.95, 0.93, 0.86), "ui_semibold", 342)
	body.add_child(tagl)
	body.add_child(UIKit.hsep(Color(0.3, 0.36, 0.52, 0.55), 1))

	body.add_child(UIKit.label("IN THE HALLWAY", 7, UIKit.GOLD, "pixel_bold"))
	body.add_child(UIKit.label_wrapped("\"%s\"" % str(c.get("quote", "...")), 10, Color(0.95, 0.88, 0.7), "ui", 342))

	# perk card
	var perk_card := PanelContainer.new()
	perk_card.add_theme_stylebox_override("panel", UIKit.sb(Color(0.06, 0.11, 0.17, 0.95), Color(0.25, 0.62, 0.58, 0.75), 1, 5))
	body.add_child(perk_card)
	var pv := UIKit.vbox(1)
	perk_card.add_child(pv)
	pv.add_child(UIKit.label("SQUAD PERK  //  %s" % str(c.get("perk_text", "—")), 9, UIKit.TEAL, "pixel_bold"))
	pv.add_child(UIKit.label_wrapped("Applies to your stats while %s is ACTIVE." % str(c.get("name", "they")), 8, UIKit.MUTED, "ui", 322))

	# gear card
	var gear: Dictionary = Game.companion_gear(cid)
	var cb: Dictionary = Game.companion_combat_bonus(cid)
	var gear_card := PanelContainer.new()
	gear_card.add_theme_stylebox_override("panel", UIKit.sb(Color(0.08, 0.09, 0.16, 0.95), Color(0.55, 0.45, 0.75, 0.75), 1, 5))
	body.add_child(gear_card)
	var gv := UIKit.vbox(2)
	gear_card.add_child(gv)
	gv.add_child(UIKit.label("GIFTED GEAR", 7, Color(0.82, 0.7, 1.0), "pixel_bold"))
	if gear.is_empty():
		gv.add_child(UIKit.label_wrapped("Nothing yet. Gift a spare item from your backpack and it becomes this classmate's battle gear — better items make them hit harder and stay up longer.", 8, UIKit.MUTED, "ui", 322))
	else:
		var gr: Color = GameData.rarity_color(str(gear.get("rarity", "common")))
		var gn := UIKit.label(GameData.display_name(gear), 11, gr.lerp(Color(1, 1, 1), 0.2), "ui_bold")
		gn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gv.add_child(gn)
		gv.add_child(UIKit.label("POWER %d  →  +%d%% ally damage, +%d%% ally HP" % [int(round(float(cb.get("power", 0.0)))), int(round((float(cb.get("damage_mult", 1.0)) - 1.0) * 100.0)), int(round((float(cb.get("hp_mult", 1.0)) - 1.0) * 100.0))], 8, Color(0.78, 0.88, 1.0), "ui_semibold"))
		var ret_btn := UIKit.button("RETURN TO BACKPACK", UIKit.MUTED, false, Vector2(170, 20), 8)
		ret_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ret_btn.pressed.connect(func():
			if Game.take_back_companion_gear(cid):
				Game.save_game()
				Audio.play_ui_click()
				_set_notice("Returned %s to your backpack." % GameData.display_name(gear))
				refresh()
		)
		gv.add_child(ret_btn)
	if not unlocked:
		body.add_child(UIKit.label_wrapped("%s. You'll need to take that territory before they'll fight beside you." % _unlock_label(c), 9, Color(1.0, 0.7, 0.55), "ui_semibold", 342))

	# pinned action row
	var row := UIKit.hbox(4)
	detail_box.add_child(row)
	var toggle := UIKit.button("BENCH" if active else "ACTIVATE", UIKit.GOLD if active else UIKit.TEAL, not active, Vector2(0, 26), 11)
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle.disabled = not unlocked
	toggle.tooltip_text = "Take %s off the active squad." % str(c.get("name", "them")) if active else "Bring %s into the next battle (max %d active)." % [str(c.get("name", "them")), Game.CREW_CAP]
	toggle.pressed.connect(func():
		if Game.set_companion_active(cid, not active):
			Game.save_game()
			Audio.sfx("ui_confirm", 1.0, -3.0)
			if active:
				var bl: String = Game.crew_moment_line(cid, "bench")
				_set_notice(bl if bl != "" else "%s is now BENCHED." % str(c.get("name", "Classmate")))
			else:
				_set_notice("%s is now ACTIVE." % str(c.get("name", "Classmate")))
			refresh()
		else:
			_set_notice("Crew is full (%d active) — bench someone first." % Game.CREW_CAP if not active else "At least one classmate has to stay in the squad.")
			refresh()
	)
	row.add_child(toggle)
	var gift := UIKit.button("GIFT BEST SPARE", UIKit.TEAL, false, Vector2(0, 26), 10)
	gift.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gift.disabled = not unlocked
	gift.tooltip_text = "Give this classmate your strongest spare item (never an upgrade for you)."
	gift.pressed.connect(func():
		var res: Dictionary = Game.auto_gift_best(cid)
		if res.is_empty():
			_set_notice("No spare gear to give — win some loot first.")
			refresh()
		else:
			Game.save_game()
			Audio.sfx("ui_confirm", 1.0, -3.0)
			var nm2: String = GameData.display_name(res.get("item", {}))
			var gl: String = Game.crew_moment_line(cid, "gift", {"item": nm2})
			_set_notice(gl if gl != "" else "Gifted %s to %s%s." % [nm2, str(c.get("name", "them")), (" (old gear returned)" if not res.get("old", {}).is_empty() else "")])
			refresh()
	)
	row.add_child(gift)


func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
