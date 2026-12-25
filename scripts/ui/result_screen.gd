class_name ResultScreen
extends Control
## Post-battle overlay for victory (spoils, captured territory, unlocks) and defeat
## (retry / retreat). Everything shown comes from the BattleController summary dictionary.

signal continue_requested
signal retry_requested
signal retreat_requested
signal title_requested

const PANEL_W := 588.0
const PANEL_H := 350.0

var f_px: Font
var f_pxb: Font
var f_ui: Font
var f_uib: Font
var f_uis: Font
var content: VBoxContainer
var _first_btn: Button
var summary: Dictionary = {}
var is_victory: bool = true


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
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.8)
	UIKit.full_rect(dim)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.panel_style(UIKit.GOLD, UIKit.PANEL, 1, 9))
	panel.position = Vector2((640.0 - PANEL_W) * 0.5, (360.0 - PANEL_H) * 0.5)
	panel.size = Vector2(PANEL_W, PANEL_H)
	add_child(panel)
	content = UIKit.vbox(2)
	panel.add_child(content)


func open_victory(p_summary: Dictionary) -> void:
	summary = p_summary
	is_victory = true
	_build()
	visible = true
	if _first_btn != null and is_instance_valid(_first_btn):
		_first_btn.call_deferred("grab_focus")


func open_defeat(p_summary: Dictionary) -> void:
	summary = p_summary
	is_victory = false
	_build()
	visible = true
	if _first_btn != null and is_instance_valid(_first_btn):
		_first_btn.call_deferred("grab_focus")


func _unhandled_input(event: InputEvent) -> void:
	if not visible or event.is_action_pressed("ui_accept"):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_victory:
			continue_requested.emit()
		else:
			retreat_requested.emit()


func _clear() -> void:
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()


func _build() -> void:
	_clear()
	if is_victory:
		_build_victory()
	else:
		_build_defeat()


func _stat_chip(text: String, value: String, col: Color) -> Control:
	var v := UIKit.vbox(0)
	v.add_child(UIKit.label(text, 6, UIKit.MUTED, "pixel_bold"))
	v.add_child(UIKit.label(value, 15, col, "ui_bold"))
	return v


func _build_victory() -> void:
	var s := summary
	var newly: bool = bool(s.get("newly_captured", false))
	var tname: String = str(s.get("name", "Territory")).to_upper()
	# header
	var head := UIKit.hbox(8)
	content.add_child(head)
	var left := UIKit.vbox(0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(left)
	left.add_child(UIKit.label("BATTLE COMPLETE  //  " + ("TERRITORY CAPTURED!" if newly else "SKIRMISH CLEARED"), 8, UIKit.GOLD, "pixel_bold"))
	left.add_child(UIKit.label(tname, 24, UIKit.INK, "ui_bold"))
	left.add_child(UIKit.label(str(s.get("subtitle", "")) + "  —  " + str(s.get("victory_line", "")), 10, Color(0.86, 0.9, 0.97), "ui"))
	var rk: String = str(s.get("rank", "C"))
	var rkc: Color = Color(1.0, 0.86, 0.36) if rk == "S" else (Color(0.62, 0.92, 1.0) if rk == "A" else (Color(0.72, 0.9, 0.72) if rk == "B" else Color(0.8, 0.8, 0.86)))
	var tsec: int = int(s.get("time", 0))
	var bsec: float = float(s.get("best_time", 0.0))
	var mod_lbl: String = str(s.get("modifier_label", "NONE"))
	left.add_child(UIKit.label("RANK  %s%s   //   BEST %s   //   TIME %d:%02d   //   DAMAGE %d%s" % [rk, ("  NEW!" if bool(s.get("rank_improved", false)) else ""), str(s.get("best_rank", rk)), tsec / 60, tsec % 60, int(s.get("damage_taken", 0)), ("" if mod_lbl == "NONE" else "   //   CHALLENGE: " + mod_lbl)], 9, rkc, "pixel_bold"))
	if bool(s.get("route_cleared", false)):
		left.add_child(UIKit.label("LANE CLEARED: " + str(s.get("route_name", "ROUTE")).to_upper(), 10, Color(0.8, 0.66, 1.0), "pixel_bold"))
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UIKit.sb(Color(0.3, 0.24, 0.08, 0.95), UIKit.GOLD, 1, 6))
	var bv := UIKit.vbox(0)
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	badge.add_child(bv)
	bv.add_child(UIKit.label("HELD" if newly else "HELD (AGAIN)", 12, UIKit.GOLD, "pixel_bold", HORIZONTAL_ALIGNMENT_CENTER))
	bv.add_child(UIKit.label("%d / %d" % [Game.owned_count(), Game.total_territories()], 10, UIKit.INK, "pixel_bold", HORIZONTAL_ALIGNMENT_CENTER))
	head.add_child(badge)
	content.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))

	var cols := UIKit.hbox(12)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(cols)

	# ---------------- left: spoils
	var lcol := UIKit.vbox(3)
	lcol.custom_minimum_size.x = 304
	cols.add_child(lcol)
	lcol.add_child(UIKit.label("SPOILS OF WAR", 8, UIKit.TEAL, "pixel_bold"))
	var chips := UIKit.hbox(14)
	lcol.add_child(chips)
	chips.add_child(_stat_chip("EXPERIENCE", "+%d XP" % int(s.get("xp", 0)), Color(0.55, 0.82, 1.0)))
	chips.add_child(_stat_chip("LUNCH MONEY", "+$%d" % int(s.get("money", 0)), UIKit.GOLD))
	chips.add_child(_stat_chip("LEVEL", "%d%s" % [Game.level(), ("  ▲%d" % int(s.get("levels_gained", 0))) if int(s.get("levels_gained", 0)) > 0 else ""], Color(0.6, 0.92, 0.62)))
	var chips2 := UIKit.hbox(14)
	lcol.add_child(chips2)
	chips2.add_child(_stat_chip("KILLS", str(int(s.get("kills", 0))), Color(0.95, 0.62, 0.4)))
	chips2.add_child(_stat_chip("TIME", UIKit.format_time(float(s.get("time", 0.0))), UIKit.INK))
	chips2.add_child(_stat_chip("BEST COMBO", str(int(s.get("combo_best", 0))), Color(1.0, 0.82, 0.4)))
	lcol.add_child(UIKit.hsep(Color(0.3, 0.36, 0.52, 0.55), 1))
	# reward item
	var item: Dictionary = s.get("reward_item", {})
	if not item.is_empty():
		var rcol: Color = GameData.rarity_color(str(item.get("rarity", "common")))
		lcol.add_child(UIKit.label("TERRITORY REWARD ITEM", 8, UIKit.TEAL, "pixel_bold"))
		var rcard := PanelContainer.new()
		rcard.add_theme_stylebox_override("panel", UIKit.sb(Color(0.08, 0.11, 0.19, 0.96), Color(rcol.r, rcol.g, rcol.b, 0.8), 1, 6))
		lcol.add_child(rcard)
		var rv := UIKit.vbox(1)
		rcard.add_child(rv)
		var rrow := UIKit.hbox(4)
		rv.add_child(rrow)
		var iname := UIKit.label(GameData.display_name(item), 13, rcol.lerp(Color(1, 1, 1), 0.15), "ui_bold")
		iname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		iname.clip_text = true
		rrow.add_child(iname)
		var info: Dictionary = s.get("reward_info", {})
		if bool(info.get("upgrade", false)):
			rrow.add_child(UIKit.label("▲ UPGRADE +%d%%" % int(round(maxf(0.0, (float(info.get("power", 0.0)) / maxf(float(info.get("old_power", 1.0)), 0.01) - 1.0) * 100.0))), 7, UIKit.GREEN, "pixel_bold"))
		rv.add_child(UIKit.label(UIKit.item_subtitle(item), 7, UIKit.MUTED, "pixel_bold"))
		var lines: Array = GameData.item_stat_lines(item)
		var stat_text: String = "  •  ".join(lines.slice(0, 5))
		rv.add_child(UIKit.label_wrapped(stat_text, 9, UIKit.INK, "ui_semibold", 288))
		rv.add_child(UIKit.label("Added to your backpack. Equip it now or from GEAR [TAB].", 8, UIKit.MUTED, "ui"))
	else:
		lcol.add_child(UIKit.label("No reward item this time.", 9, UIKit.MUTED, "ui"))
	# bonus text
	if newly and str(s.get("bonus_text", "")) != "":
		lcol.add_child(UIKit.spacer(1))
		var bcard := PanelContainer.new()
		bcard.add_theme_stylebox_override("panel", UIKit.sb(Color(0.055, 0.10, 0.11, 0.95), Color(0.26, 0.6, 0.54, 0.8), 1, 5))
		lcol.add_child(bcard)
		var bbv := UIKit.vbox(0)
		bcard.add_child(bbv)
		bbv.add_child(UIKit.label("NEW TERRITORY BONUS  //  ACTIVE NOW", 7, UIKit.TEAL, "pixel_bold"))
		bbv.add_child(UIKit.label_wrapped(str(s.get("bonus_text", "")), 10, Color(0.84, 0.97, 0.9), "ui_semibold", 286))

	# ---------------- right: campaign changes
	var rcol2 := UIKit.vbox(3)
	rcol2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(rcol2)
	rcol2.add_child(UIKit.label("CAMPUS REPORT", 8, UIKit.TEAL, "pixel_bold"))
	rcol2.add_child(UIKit.label("TERRITORIES HELD  %d / %d" % [Game.owned_count(), Game.total_territories()], 10, UIKit.INK, "ui_bold"))
	# grade progress bars
	for g in GameData.grades:
		var gid: int = int(g.get("id", 1))
		var prog: Array = Game.grade_progress(gid)
		var gr := UIKit.hbox(4)
		rcol2.add_child(gr)
		var gl := UIKit.label("%s  %s" % [str(g.get("chapter", "")), str(g.get("name", ""))], 8, UIKit.MUTED, "ui_semibold")
		gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gr.add_child(gl)
		gr.add_child(UIKit.label("%d/%d" % [int(prog[0]), int(prog[1])], 8, UIKit.GOLD_SOFT if int(prog[0]) > 0 else UIKit.DIM, "pixel_bold"))
		var bar_bg := ColorRect.new()
		bar_bg.color = Color(0.12, 0.15, 0.24)
		bar_bg.custom_minimum_size = Vector2(0, 4)
		bar_bg.clip_contents = true
		rcol2.add_child(bar_bg)
		var frac: float = float(int(prog[0])) / maxf(1.0, float(int(prog[1])))
		var bar := ColorRect.new()
		bar.color = Color(0.95, 0.78, 0.32) if int(prog[0]) > 0 else Color(0.3, 0.36, 0.5)
		bar.position = Vector2(0, 0)
		bar.size = Vector2(214.0 * frac, 4)
		bar_bg.add_child(bar)
	rcol2.add_child(UIKit.hsep(Color(0.3, 0.36, 0.52, 0.55), 1))
	var available_now: Array = Game.available_territories()
	var nxt: String = Game.next_recommended()
	var next_lbl := UIKit.label("NEXT TARGET", 8, UIKit.TEAL, "pixel_bold")
	rcol2.add_child(next_lbl)
	if nxt != "":
		var nt: Dictionary = GameData.territory(nxt)
		var nname := UIKit.label("%s  //  LV %d  //  %s" % [str(nt.get("name", nxt)), int(nt.get("level", 1)), str(GameData.faction(str(nt.get("faction", ""))).get("name", "")).to_upper()], 11, Color(1.0, 0.88, 0.62), "ui_bold")
		nname.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nname.custom_minimum_size.x = 200
		rcol2.add_child(nname)
	else:
		rcol2.add_child(UIKit.label("No open fronts. The school is yours.", 10, UIKit.GREEN, "ui_semibold"))
	if available_now.size() > 1:
		var names: Array = []
		for tid in available_now:
			names.append(str(GameData.territory(str(tid)).get("name", tid)))
		var ol := UIKit.label_wrapped("OPEN FRONTS: " + ", ".join(names), 8, UIKit.MUTED, "ui_semibold", 200)
		rcol2.add_child(ol)
	if bool(s.get("campaign_complete", false)):
		var fin := UIKit.label_wrapped("PRINCIPAL POWERS IS DEFEATED. Every hall, classroom and lunch table in Pinecrest answers to you now. The final bell is yours to ring.", 9, Color(1.0, 0.86, 0.45), "ui_semibold", 208)
		rcol2.add_child(fin)
	elif not (s.get("chapter", {}) as Dictionary).is_empty():
		var ch: Dictionary = s.get("chapter", {})
		var chl := UIKit.label_wrapped("NEW CHAPTER UNLOCKED: %s — %s" % [str(ch.get("chapter", "")), str(ch.get("title", ""))], 9, Color(0.6, 0.95, 0.88), "ui_bold", 208)
		rcol2.add_child(chl)
	rcol2.add_child(UIKit.spacer(1))
	var attr_note := UIKit.label_wrapped("Spend attribute points and equip upgrades in GEAR [TAB]. Lunch money can open Mystery Lockers on the map.", 8, UIKit.MUTED, "ui", 204)
	rcol2.add_child(attr_note)

	# ---------------- buttons
	content.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))
	var btns := UIKit.hbox(6)
	content.add_child(btns)
	var item2: Dictionary = s.get("reward_item", {})
	if not item2.is_empty() and not Game.is_equipped(str(item2.get("id", ""))):
		var eqb := UIKit.button("EQUIP REWARD", Color(str(GameData.rarity(item2.get("rarity", "common")).get("color", "#ffffff"))).lerp(UIKit.GOLD, 0.3), false, Vector2(132, 27), 11)
		eqb.pressed.connect(func():
			if Game.equip(str(item2.get("id", ""))):
				Game.save_game()
				Audio.sfx("ui_confirm", 1.0, -3.0)
			continue_requested.emit()
		)
		btns.add_child(eqb)
	var gearb := UIKit.button("GEAR [TAB]", UIKit.GOLD_SOFT, false, Vector2(98, 27), 11)
	gearb.pressed.connect(func():
		var main := get_tree().current_scene
		if main != null and main.has_method("open_inventory"):
			main.open_inventory()
	)
	btns.add_child(gearb)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(sp)
	var cont := UIKit.button("CONTINUE  →", UIKit.GOLD, true, Vector2(190, 27), 13)
	_first_btn = cont
	cont.pressed.connect(func(): continue_requested.emit())
	btns.add_child(cont)


func _build_defeat() -> void:
	var s := summary
	content.add_child(UIKit.label("BATTLE LOST  //  " + str(s.get("name", "ROOM 1A")).to_upper(), 8, UIKit.RED, "pixel_bold"))
	content.add_child(UIKit.label("DETENTION... AGAIN?", 28, UIKit.INK, "ui_bold"))
	content.add_child(UIKit.label("You got carried out on a metaphorical stretcher. The school saw everything, and it is already texting about it.", 10, UIKit.MUTED, "ui"))
	content.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))
	var chips := UIKit.hbox(16)
	content.add_child(chips)
	chips.add_child(_stat_chip("KILLS", str(int(s.get("kills", 0))), UIKit.INK))
	chips.add_child(_stat_chip("TIME SURVIVED", UIKit.format_time(float(s.get("time", 0.0))), UIKit.INK))
	chips.add_child(_stat_chip("YOUR LEVEL", str(Game.level()), UIKit.GOLD))
	chips.add_child(_stat_chip("SNACKS EATEN", "yes", UIKit.MUTED))
	content.add_child(UIKit.label_wrapped("Nothing is lost: your territory, loot and XP are safe. The only thing damaged is your permanent record, and honestly it was never that impressive.", 10, Color(0.86, 0.9, 0.96), "ui", 540))
	content.add_child(UIKit.label("TIP: spend attribute points and equip loot in GEAR [TAB], save HALL STORM for clusters, and dash sideways out of red rings and lanes.", 9, UIKit.TEAL, "ui_semibold"))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(sp)
	content.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))
	var btns := UIKit.hbox(6)
	content.add_child(btns)
	var retry := UIKit.button("RETRY BATTLE", UIKit.GOLD, true, Vector2(170, 28), 13)
	_first_btn = retry
	retry.pressed.connect(func(): retry_requested.emit())
	btns.add_child(retry)
	var retreat := UIKit.button("RETREAT TO MAP", UIKit.TEAL, false, Vector2(150, 28), 11)
	retreat.pressed.connect(func(): retreat_requested.emit())
	btns.add_child(retreat)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(sp2)
	var titleb := UIKit.button("TITLE SCREEN", UIKit.MUTED, false, Vector2(110, 28), 10)
	titleb.pressed.connect(func(): title_requested.emit())
	btns.add_child(titleb)
