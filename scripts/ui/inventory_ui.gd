class_name InventoryUI
extends Control
## Gear & Permanent Record overlay: character sheet with attribute allocation, equipment
## slots, sortable bag list with rarity/upgrade markers, and a detail/comparison panel.
## Used on the campaign map and (pausing the fight) during battle.

signal closed

const COL_L: float = 190.0
const COL_M: float = 210.0
const COL_R: float = 196.0

var f_px: Font
var f_pxb: Font
var f_ui: Font
var f_uib: Font
var f_uis: Font

var col_left: VBoxContainer
var col_mid: VBoxContainer
var col_right: VBoxContainer
var inv_scroll: ScrollContainer
var inv_list: VBoxContainer
var equip_box: VBoxContainer
var attr_box: VBoxContainer
var stats_box: VBoxContainer
var detail_box: VBoxContainer
var top_info: Label
var footer_note: Label
var money_label: Label
var _selected_id: String = ""
var _scroll_memory: int = 0
var _char_viewport: SubViewport
var _char_model: CharacterModel
var _char_caption: Label
var _record_modal: Control = null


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
	# header
	var header := UIKit.hbox(6)
	root.add_child(header)
	var title := UIKit.label("GEAR  &  PERMANENT RECORD", 14, UIKit.GOLD, "ui_bold")
	header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	money_label = UIKit.label("LUNCH $0", 8, UIKit.GREEN, "pixel_bold")
	money_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(money_label)
	var rec_btn := UIKit.button("RECORD", UIKit.GOLD_SOFT, false, Vector2(64, 22), 9)
	rec_btn.pressed.connect(_show_record_modal)
	header.add_child(rec_btn)
	var best_btn := UIKit.button("EQUIP BEST", UIKit.TEAL, true, Vector2(80, 22), 9)
	best_btn.tooltip_text = "Equip the strongest item you own in every slot."
	best_btn.pressed.connect(func():
		var res: Dictionary = Game.equip_best()
		if int(res.get("changed", 0)) > 0:
			Audio.sfx("ui_confirm", 1.0, -3.0)
			_set_notice("Equipped %d upgrade%s: %s" % [int(res["changed"]), "" if int(res["changed"]) == 1 else "s", ", ".join(res.get("detail", []))])
		else:
			_set_notice("Already wearing your best gear.")
		refresh()
	)
	header.add_child(best_btn)
	var junk_btn := UIKit.button("SELL JUNK", UIKit.GOLD_SOFT, false, Vector2(78, 22), 9)
	junk_btn.tooltip_text = "Sell every spare item that is weaker than what you have equipped."
	junk_btn.pressed.connect(func():
		var res2: Dictionary = Game.sell_junk()
		if int(res2.get("count", 0)) > 0:
			Audio.sfx("coin", 0.8, -3.0)
			_set_notice("Sold %d spare%s for $%d." % [int(res2["count"]), "" if int(res2["count"]) == 1 else "s", int(res2["money"])])
		else:
			_set_notice("Nothing to sell — no weaker spares in the bag.")
		refresh()
	)
	header.add_child(junk_btn)
	var close_btn := UIKit.button("CLOSE ✕", UIKit.GOLD_SOFT, false, Vector2(68, 22), 9)
	close_btn.pressed.connect(func(): closed.emit())
	header.add_child(close_btn)
	root.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))
	# three columns
	var cols := UIKit.hbox(8)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)
	# left column
	var left_panel := PanelContainer.new()
	left_panel.add_theme_stylebox_override("panel", UIKit.sb(Color(0.065, 0.095, 0.16, 0.95), Color(0.28, 0.36, 0.52, 0.7), 1, 6))
	left_panel.custom_minimum_size.x = COL_L
	cols.add_child(left_panel)
	col_left = UIKit.vbox(3)
	left_panel.add_child(col_left)
	# mid column
	var mid_panel := PanelContainer.new()
	mid_panel.add_theme_stylebox_override("panel", UIKit.sb(Color(0.065, 0.095, 0.16, 0.95), Color(0.28, 0.36, 0.52, 0.7), 1, 6))
	mid_panel.custom_minimum_size.x = COL_M
	cols.add_child(mid_panel)
	var mid_vbox := UIKit.vbox(2)
	mid_panel.add_child(mid_vbox)
	mid_vbox.add_child(_build_char_preview())
	col_mid = UIKit.vbox(3)
	mid_vbox.add_child(col_mid)
	# right column
	var right_panel := PanelContainer.new()
	right_panel.add_theme_stylebox_override("panel", UIKit.sb(Color(0.075, 0.105, 0.18, 0.95), Color(0.95, 0.78, 0.36, 0.65), 1, 6))
	right_panel.custom_minimum_size.x = COL_R
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right_panel)
	col_right = UIKit.vbox(3)
	right_panel.add_child(col_right)
	# footer
	footer_note = UIKit.label("Click an item to inspect  •  EQUIP BEST upgrades every slot  •  SELL JUNK clears spare gear  •  TRAIN +1 costs lunch money  •  TAB closes", 7, UIKit.MUTED, "ui")
	root.add_child(footer_note)


func _build_char_preview() -> Control:
	var pv := PanelContainer.new()
	pv.custom_minimum_size = Vector2(COL_M - 16, 78)
	pv.add_theme_stylebox_override("panel", UIKit.sb(Color(0.035, 0.055, 0.10, 0.97), Color(0.95, 0.78, 0.36, 0.6), 1, 4))
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(COL_M - 22, 70)
	holder.clip_contents = true
	pv.add_child(holder)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svc.position = Vector2.ZERO
	svc.size = Vector2(COL_M - 22, 70)
	holder.resized.connect(func(): svc.size = holder.size)
	holder.add_child(svc)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.size = Vector2i(180, 70)
	sv.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	svc.add_child(sv)
	_char_viewport = sv
	var cam := Camera3D.new()
	cam.fov = 32.0
	cam.near = 0.1
	cam.far = 12.0
	sv.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 1.02, -4.5), Vector3(0.0, 0.98, 0.0), Vector3.UP)
	cam.current = true
	_char_model = CharacterModel.new()
	sv.add_child(_char_model)
	_char_model.setup("player", 1.0, str(Game.get_stats().get("weapon_model", "meterstick")))
	_char_caption = UIKit.label("LIVE LOADOUT", 6, Color(1.0, 0.93, 0.72), "pixel_bold")
	_char_caption.position = Vector2(4, 2)
	holder.add_child(_char_caption)
	return pv


func _refresh_char_preview() -> void:
	if _char_model == null:
		return
	var wmodel: String = str(Game.get_stats().get("weapon_model", "meterstick"))
	var label: String = "WEARING // " + str(Game.get_stats().get("weapon_name", "Bare Hands"))
	var it: Dictionary = Game.get_item(_selected_id)
	if not it.is_empty() and str(it.get("slot", "")) == "weapon":
		var wb: Dictionary = GameData.base(str(it.get("base", "")))
		var mdl: String = str(wb.get("model", ""))
		if mdl != "":
			wmodel = mdl
			label = "TRYING // " + str(GameData.display_name(it))
	_char_model.set_weapon(wmodel)
	if _char_caption != null:
		_char_caption.text = label.substr(0, 36).to_upper()




func _show_record_modal() -> void:
	if _record_modal != null and is_instance_valid(_record_modal):
		_record_modal.queue_free()
	_record_modal = Control.new()
	UIKit.full_rect(_record_modal)
	_record_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_record_modal.z_index = 20
	add_child(_record_modal)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.05, 0.9)
	UIKit.full_rect(dim)
	_record_modal.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.panel_style(UIKit.GOLD, UIKit.PANEL, 1, 6))
	panel.position = Vector2(95, 48)
	panel.size = Vector2(450, 264)
	_record_modal.add_child(panel)
	var v := UIKit.vbox(5)
	panel.add_child(v)
	v.add_child(UIKit.label("PERMANENT RECORD  //  OFFICE COPY", 12, UIKit.GOLD, "ui_bold"))
	v.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(434, 188)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var list := UIKit.vbox(3)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	var events: Array = Game.recent_events(20)
	if events.is_empty():
		list.add_child(UIKit.label_wrapped("Nothing on file yet. Suspicious.", 10, UIKit.INK, "ui", 420))
	else:
		for i in range(events.size() - 1, -1, -1):
			list.add_child(UIKit.label_wrapped("• " + str(events[i]), 9, Color(0.9, 0.92, 0.98), "ui", 420))
	v.add_child(UIKit.label_wrapped("The office cannot stand you. Principal Powers reads this out loud.", 8, Color(0.95, 0.78, 0.42), "ui_semibold", 434))
	var close := UIKit.button("BACK TO GEAR", UIKit.GOLD, true, Vector2(150, 24), 10)
	close.call_deferred("grab_focus")
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func():
		if _record_modal != null and is_instance_valid(_record_modal):
			_record_modal.queue_free()
			_record_modal = null
	)
	v.add_child(close)


func open() -> void:
	visible = true
	_set_notice("")
	if _selected_id == "" or Game.get_item(_selected_id).is_empty():
		var w: Dictionary = Game.get_equipped("weapon")
		_selected_id = str(w.get("id", ""))
	refresh()


func refresh() -> void:
	if not visible:
		return
	if money_label != null:
		money_label.text = "LUNCH $%d" % Game.money()
	_refresh_left()
	_refresh_mid()
	_refresh_right()
	_refresh_char_preview()
	_restore_focus.call_deferred()


func _restore_focus() -> void:
	if not visible or _record_modal != null:
		return
	for box in [equip_box, inv_list]:
		if box == null or not is_instance_valid(box):
			continue
		for ch in box.get_children():
			if ch is Button and ch.has_meta("iid") and str(ch.get_meta("iid")) == _selected_id:
				ch.grab_focus()
				return


func _process(delta: float) -> void:
	if visible and _char_model != null and is_instance_valid(_char_model):
		_char_model.rotation.y = fmod(_char_model.rotation.y + delta * 0.45, TAU)


func _set_notice(text: String) -> void:
	if footer_note == null:
		return
	if text == "":
		footer_note.text = "Click an item to inspect  •  EQUIP BEST upgrades every slot  •  SELL JUNK clears spare gear  •  TRAIN +1 costs lunch money  •  TAB closes"
		footer_note.add_theme_color_override("font_color", UIKit.MUTED)
	else:
		footer_note.text = text
		footer_note.add_theme_color_override("font_color", UIKit.GOLD)


# ------------------------------------------------------------------ left: character sheet
func _refresh_left() -> void:
	_clear(col_left)
	var st: Dictionary = Game.get_stats()
	col_left.add_child(UIKit.label("NEW KID  //  LEVEL %d" % Game.level(), 10, UIKit.INK, "ui_bold"))
	var xrow := UIKit.hbox(4)
	col_left.add_child(xrow)
	xrow.add_child(UIKit.label("XP %d / %d" % [Game.xp(), Game.xp_needed()], 7, Color(0.72, 0.88, 1.0), "pixel_bold"))
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0.12, 0.15, 0.24)
	bar_bg.custom_minimum_size = Vector2(66, 6)
	bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_bg.clip_contents = true
	xrow.add_child(bar_bg)
	var frac: float = float(Game.xp()) / maxf(1.0, float(Game.xp_needed()))
	var bar_fill := ColorRect.new()
	bar_fill.color = Color(0.35, 0.78, 0.95)
	bar_fill.position = Vector2(0, 0)
	bar_bg.add_child(bar_fill)
	bar_bg.resized.connect(func(): bar_fill.size = Vector2(maxf(2.0, bar_bg.size.x * frac), 6))
	bar_fill.size = Vector2(maxf(2.0, 66.0 * frac), 6)
	col_left.add_child(UIKit.hsep(Color(0.3, 0.36, 0.52, 0.55), 1))
	var ap: int = Game.attr_points()
	var arow := UIKit.hbox(4)
	col_left.add_child(arow)
	var al := UIKit.label("ATTRIBUTES", 8, UIKit.TEAL, "pixel_bold")
	al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arow.add_child(al)
	arow.add_child(UIKit.label(("+%d POINTS!" % ap) if ap > 0 else "0 points", 7, UIKit.GOLD if ap > 0 else UIKit.DIM, "pixel_bold"))
	attr_box = UIKit.vbox(1)
	col_left.add_child(attr_box)
	var attrs: Dictionary = Game.attrs()
	for a in Game.ATTRS:
		var info: Dictionary = Game.ATTR_INFO[a]
		var row := UIKit.hbox(4)
		attr_box.add_child(row)
		var nl := UIKit.label(str(info["name"]), 9, Color(0.95, 0.92, 0.82), "ui_bold")
		nl.custom_minimum_size.x = 52
		row.add_child(nl)
		var total_val: int = int(st.get(a, 1))
		var base_val: int = int(attrs.get(a, 1))
		var vt := str(total_val)
		if total_val > base_val:
			vt += "  (+%d gear)" % (total_val - base_val)
		var val_lbl := UIKit.label(vt, 9, UIKit.INK, "ui_semibold")
		val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(val_lbl)
		var plus := UIKit.button("+", UIKit.GOLD, ap > 0, Vector2(26, 19), 12)
		plus.disabled = ap <= 0
		plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		plus.pressed.connect(func():
			if Game.allocate_attr(a):
				Game.save_game()
				Audio.sfx("ui_confirm", 1.0, -4.0)
				refresh()
		)
		row.add_child(plus)
	attr_box.add_child(UIKit.label("Might dmg • Grit HP • Speed move/atk • Focus crit/hype", 6, UIKit.DIM, "ui"))
	col_left.add_child(UIKit.hsep(Color(0.3, 0.36, 0.52, 0.55), 1))
	var srow := UIKit.hbox(4)
	col_left.add_child(srow)
	var sl := UIKit.label("COMBAT NUMBERS", 8, UIKit.TEAL, "pixel_bold")
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srow.add_child(sl)
	srow.add_child(UIKit.label("ATK %d" % int(st.get("weapon_damage", 0)), 7, UIKit.GOLD, "pixel_bold"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 1)
	col_left.add_child(grid)
	var cells := [
		["Max HP", str(int(st.get("max_hp", 0)))],
		["Damage", "%d (x%.2f)" % [int(st.get("weapon_damage", 0)), float(st.get("damage_mult", 1.0))]],
		["Attack Rate", "%.2f/s" % float(st.get("attack_rate", 1.0))],
		["Crit", "%d%% (x%.2f)" % [int(round(float(st.get("crit", 0.0)) * 100.0)), float(st.get("crit_mult", 1.75))]],
		["Armor", "%d (-%d%%)" % [int(round(float(st.get("armor", 0.0)))), int(round(float(st.get("damage_reduction", 0.0)) * 100.0))]],
		["Move Speed", "%.2f" % float(st.get("move_speed", 5.4))],
		["Life Steal", "%d%%" % int(round(float(st.get("lifesteal", 0.0)) * 100.0))],
		["Special", "x%.2f  cost %d" % [float(st.get("special_power", 1.0)), int(st.get("special_cost", 60))]],
		["Hype Gain", "+%d%%" % int(round((float(st.get("hype_gain", 1.0)) - 1.0) * 100.0))],
		["Loot Luck", "+%d%%" % int(round(float(st.get("loot_luck", 0.0)) * 100.0))],
		["XP Gain", "+%d%%" % int(round((float(st.get("xp_mult", 1.0)) - 1.0) * 100.0))],
		["Allies / Snacks", "%d / %d" % [int(st.get("allies", 1)), int(st.get("snacks", 1))]],
	]
	for cc in cells:
		var cell := UIKit.hbox(3)
		cell.custom_minimum_size.x = 86
		var k := UIKit.label(str(cc[0]), 8, UIKit.MUTED, "ui_semibold")
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(k)
		cell.add_child(UIKit.label(str(cc[1]), 8, UIKit.INK, "ui_semibold"))
		grid.add_child(cell)
	col_left.add_child(UIKit.spacer(1))
	col_left.add_child(UIKit.label_wrapped("Equipment stats update live when you equip. Attribute points are +2 per level.", 7, UIKit.DIM, "ui", COL_L - 16))


# ------------------------------------------------------------------ mid: equipped + bag
func _refresh_mid() -> void:
	_clear(col_mid)
	col_mid.add_child(UIKit.label("EQUIPPED", 8, UIKit.TEAL, "pixel_bold"))
	equip_box = UIKit.vbox(2)
	col_mid.add_child(equip_box)
	for slot in Game.EQUIP_SLOTS:
		var it: Dictionary = Game.get_equipped(slot)
		var b := _row_button(slot, it, str(it.get("id", "")) == _selected_id)
		b.pressed.connect(func():
			Audio.play_ui_click()
			_selected_id = str(it.get("id", ""))
			refresh()
		)
		equip_box.add_child(b)
	col_mid.add_child(UIKit.hsep(Color(0.3, 0.36, 0.52, 0.55), 1))
	var h := UIKit.hbox(4)
	col_mid.add_child(h)
	var bl := UIKit.label("BACKPACK  (%d)" % Game.inventory().size(), 8, UIKit.TEAL, "pixel_bold")
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(bl)
	h.add_child(UIKit.label("▲ upgrade", 7, UIKit.GREEN, "pixel_bold"))
	inv_scroll = ScrollContainer.new()
	inv_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inv_scroll.custom_minimum_size = Vector2(COL_M - 22, 72)
	inv_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inv_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	col_mid.add_child(inv_scroll)
	inv_list = UIKit.vbox(1)
	inv_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_scroll.add_child(inv_list)
	var items: Array = Game.inventory().duplicate()
	var slot_order := {"weapon": 0, "outfit": 1, "shoes": 2, "charm": 3}
	items.sort_custom(func(a, b):
		var sa: int = int(slot_order.get(str(a.get("slot", "")), 9))
		var sb: int = int(slot_order.get(str(b.get("slot", "")), 9))
		if sa != sb:
			return sa < sb
		var pa: float = GameData.item_power(a)
		var pb: float = GameData.item_power(b)
		if pa != pb:
			return pa > pb
		return str(a.get("name", "")) < str(b.get("name", ""))
	)
	if items.is_empty():
		inv_list.add_child(UIKit.label("Empty. Go take something.", 8, UIKit.DIM, "ui"))
	for it in items:
		var iid: String = str(it.get("id", ""))
		var b2 := _row_button("bag", it, iid == _selected_id)
		b2.pressed.connect(func():
			Audio.play_ui_click()
			_selected_id = iid
			refresh()
		)
		inv_list.add_child(b2)


func _row_button(kind: String, it: Dictionary, is_sel: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.set_meta("iid", str(it.get("id", "")))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(COL_M - 26, 21 if kind == "bag" else 22)
	var rcol: Color = GameData.rarity_color(str(it.get("rarity", "common")))
	var text: String = ""
	var tcol: Color = rcol.lerp(Color(1, 1, 1), 0.3)
	var fnt: Font = Assets.font("pixel_bold")
	var fsz: int = 7
	if kind == "bag":
		var eq_id: String = Game.equipped_id(str(it.get("slot", "")))
		var cur: Dictionary = Game.get_item(eq_id)
		var upmark: String = ""
		if iid_equipped(it):
			upmark = " ★"
		elif not cur.is_empty() and GameData.item_power(it) > GameData.item_power(cur) * 1.005:
			upmark = " ▲"
		text = "[%s] %s  L%d%s" % [str(it.get("slot", "")).to_upper(), GameData.display_name(it), int(it.get("level", 1)), upmark]
	else:
		text = "%s  %s" % [str(it.get("slot", "")).to_upper(), GameData.display_name(it) if not it.is_empty() else "— EMPTY —"]
		tcol = rcol.lerp(Color(1, 1, 1), 0.38)
		fnt = Assets.font("ui_bold")
		fsz = 9
	var bg := Color(0.16, 0.21, 0.33, 0.95) if is_sel else Color(0.08, 0.11, 0.19, 0.9)
	var br := UIKit.GOLD if is_sel else Color(0.24, 0.3, 0.44, 0.6)
	b.add_theme_stylebox_override("normal", UIKit.sb(bg, br, 1, 0))
	b.add_theme_stylebox_override("hover", UIKit.sb(Color(0.14, 0.2, 0.32, 0.98), rcol.lerp(Color(1, 1, 1), 0.3), 1, 0))
	b.add_theme_stylebox_override("pressed", UIKit.sb(Color(0.2, 0.26, 0.4, 1.0), UIKit.GOLD, 1, 0))
	b.add_theme_stylebox_override("focus", UIKit.sb(Color(0.2, 0.26, 0.4, 1.0), UIKit.GOLD, 2, 0))
	b.tooltip_text = (GameData.display_name(it) + " — " + "  ".join(GameData.item_stat_lines(it))) if not it.is_empty() else ""
	# Labels as children are reliable and let us style row text independently of Button theming.
	var lbl := Label.new()
	lbl.text = text
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", fnt)
	lbl.add_theme_font_size_override("font_size", fsz)
	lbl.add_theme_color_override("font_color", tcol)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.offset_left = 5
	lbl.offset_right = -5
	lbl.offset_top = 0
	lbl.offset_bottom = 0
	b.add_child(lbl)
	b.mouse_entered.connect(func(): Audio.play_ui_hover())
	b.pressed.connect(func(): Audio.play_ui_click())
	return b


func iid_equipped(it: Dictionary) -> bool:
	var eid: String = str(it.get("id", ""))
	return eid != "" and Game.is_equipped(eid)


# ------------------------------------------------------------------ right: detail
func _refresh_right() -> void:
	_clear(col_right)
	var it: Dictionary = Game.get_item(_selected_id)
	if it.is_empty():
		col_right.add_child(UIKit.label("SELECT AN ITEM", 10, UIKit.MUTED, "pixel_bold"))
		return
	var rcol: Color = GameData.rarity_color(str(it.get("rarity", "common")))
	var slot: String = str(it.get("slot", ""))
	var eq: bool = Game.is_equipped(str(it.get("id", "")))
	var cur: Dictionary = Game.get_equipped(slot)
	var iid: String = str(it.get("id", ""))
	# Everything above the action buttons lives in a clipped, scrollable column: long names,
	# many affixes and comparison deltas can never push the UI off-screen again.
	var ds := ScrollContainer.new()
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ds.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	ds.custom_minimum_size = Vector2(COL_R - 16, 100)
	col_right.add_child(ds)
	var body := UIKit.vbox(2)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.custom_minimum_size.x = COL_R - 26
	ds.add_child(body)

	var hrow := UIKit.hbox(4)
	body.add_child(hrow)
	var rl := UIKit.label(UIKit.rarity_name(it), 8, rcol, "pixel_bold")
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(rl)
	hrow.add_child(UIKit.label("EQUIPPED" if eq else "IN BAG", 7, UIKit.GREEN if eq else UIKit.MUTED, "pixel_bold"))
	var nm := UIKit.label(GameData.display_name(it), 13, rcol.lerp(Color(1, 1, 1), 0.15), "ui_bold")
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size.x = COL_R - 28
	body.add_child(nm)
	var sub := "LV %d  •  %s  •  TIER %d" % [int(it.get("level", 1)), GameData.slot_name(slot), int(it.get("upg", 0)) + 1]
	body.add_child(UIKit.label(sub, 7, UIKit.MUTED, "pixel_bold"))
	body.add_child(UIKit.hsep(Color(0.3, 0.36, 0.52, 0.55), 1))
	# stat lines, with affixes highlighted
	var st: Dictionary = it.get("stats", {})
	var aff_ids := {}
	for a in it.get("affixes", []):
		aff_ids[str(a.get("id", ""))] = true
	var prime := ["damage", "attack_rate", "reach", "arc", "knock", "armor", "max_hp", "might", "grit", "focus", "damage_pct", "crit", "attack_speed", "move_speed", "lifesteal", "hype_gain", "hype_regen", "special_power", "special_cost", "guard_break", "loot_luck", "xp_bonus"]
	var sbox := UIKit.vbox(1)
	body.add_child(sbox)
	for k in prime:
		if not st.has(k):
			continue
		var val = st[k]
		if float(val) == 0.0:
			continue
		var is_aff: bool = aff_ids.has(k)
		var line: String = ("◆ " if is_aff else "• ") + GameData.stat_line(k, val)
		var col: Color = (Color(0.96, 0.88, 0.62) if is_aff else Color(0.9, 0.93, 0.98))
		if k == "special_cost":
			col = Color(0.6, 0.95, 0.82)
		sbox.add_child(UIKit.label(line, 9, col, "ui_semibold"))
	body.add_child(UIKit.hsep(Color(0.3, 0.36, 0.52, 0.55), 1))
	# comparison
	if not cur.is_empty() and str(cur.get("id", "")) != iid:
		var pnew: float = GameData.item_power(it)
		var pcur: float = GameData.item_power(cur)
		var pct: float = (pnew / maxf(pcur, 0.01) - 1.0) * 100.0
		var ccol: Color = UIKit.GREEN if pct >= 0.0 else UIKit.RED
		var arrow: String = "▲" if pct >= 0.0 else "▼"
		body.add_child(UIKit.label_wrapped("VS EQUIPPED: %s" % str(GameData.display_name(cur)), 7, UIKit.MUTED, "pixel_bold", COL_R - 28))
		body.add_child(UIKit.label_wrapped("POWER %s %d%%" % [arrow, int(round(absf(pct)))], 11, ccol, "pixel_bold", COL_R - 28))
		var key_stats := ["damage", "attack_rate", "reach", "armor", "max_hp", "crit", "attack_speed", "move_speed", "special_power"]
		var cst: Dictionary = cur.get("stats", {})
		for k in key_stats:
			if k == "attack_rate":
				continue
			var a_v: float = float(st.get(k, 0.0))
			var b_v: float = float(cst.get(k, 0.0))
			if absf(a_v - b_v) > 0.0001:
				var diff_txt: String = ("+%.2f" % (a_v - b_v)) if (k == "move_speed") else (("+%d%%" % int(round((a_v - b_v) * 100.0))) if k in ["crit", "attack_speed", "special_power"] else ("+%d" % int(round(a_v - b_v))))
				if a_v - b_v < 0.0:
					diff_txt = diff_txt.replace("+", "-")
				body.add_child(UIKit.label("%s  %s" % [GameData.stat_line(k, a_v), diff_txt], 8, UIKit.GREEN if a_v > b_v else UIKit.RED, "ui_semibold"))
	# weapon trait (build identity)
	if slot == "weapon":
		var wbase: Dictionary = GameData.base(str(it.get("base", "")))
		var tid: String = str(wbase.get("trait", ""))
		if tid != "" and GameData.weapon_traits.has(tid):
			var ti: Dictionary = GameData.weapon_traits[tid]
			body.add_child(UIKit.hsep(Color(0.3, 0.36, 0.52, 0.55), 1))
			body.add_child(UIKit.label_wrapped("TRAIT // %s" % str(ti.get("name", tid.to_upper())), 8, UIKit.GOLD, "pixel_bold", COL_R - 28))
			body.add_child(UIKit.label_wrapped(str(ti.get("desc", "")), 8, Color(0.86, 0.9, 0.98), "ui", COL_R - 28))
	# flavor
	var flav := UIKit.label_wrapped(str(it.get("flavor", "")), 8, UIKit.MUTED, "ui", COL_R - 28)
	body.add_child(flav)

	# action buttons stay pinned below the scroll area
	var row := UIKit.hbox(4)
	col_right.add_child(row)
	if not eq:
		var eqb := UIKit.button("EQUIP", rcol.lerp(UIKit.GOLD, 0.35), true, Vector2(0, 25), 11)
		eqb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eqb.pressed.connect(func():
			if Game.equip(iid):
				Game.save_game()
				Audio.sfx("ui_confirm", 1.0, -3.0)
				_selected_id = iid
				_set_notice("Equipped %s." % GameData.display_name(it))
				refresh()
		)
		row.add_child(eqb)
	var price: int = max(5, int(round(float(it.get("value", 10)) * 0.45)))
	var sell := UIKit.button("SELL $%d" % price, UIKit.MUTED, false, Vector2(0, 25), 10)
	sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell.disabled = eq
	sell.tooltip_text = "Unequip first to sell." if eq else "Sell this item for lunch money."
	sell.pressed.connect(func():
		var sl: String = str(it.get("slot", "weapon"))
		if Game.sell_item(iid):
			Game.save_game()
			var nxt: Dictionary = Game.get_equipped(sl)
			_selected_id = str(nxt.get("id", ""))
			_set_notice("Sold %s for $%d." % [GameData.display_name(it), price])
			refresh()
	)
	row.add_child(sell)
	var upg: int = int(it.get("upg", 0))
	var ucost: int = GameData.upgrade_cost(it)
	var trow := UIKit.hbox(4)
	col_right.add_child(trow)
	if ucost > 0:
		var tb := UIKit.button("TRAIN +1  $%d" % ucost, UIKit.GOLD, Game.money() >= ucost, Vector2(0, 24), 10)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.disabled = Game.money() < ucost
		tb.tooltip_text = "Permanently boosts every stat on this item by 8%%. Max +%d." % GameData.MAX_UPGRADE
		tb.pressed.connect(func():
			if Game.upgrade_item(iid):
				Audio.sfx("levelup", 0.65, -2.0)
				_set_notice("%s trained to +%d  (−$%d)." % [str(it.get("name", "Gear")), upg + 1, ucost])
				refresh()
		)
		trow.add_child(tb)
		var cap_lbl := UIKit.label("MAX +%d" % GameData.MAX_UPGRADE, 8, UIKit.DIM, "pixel_bold")
		cap_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		trow.add_child(cap_lbl)
	else:
		var maxed := UIKit.label("TRAINED TO MAX (+%d)" % upg, 9, UIKit.GOLD, "pixel_bold")
		maxed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		trow.add_child(maxed)


func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
