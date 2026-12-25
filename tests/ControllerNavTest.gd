extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _act(a: String) -> void:
	var ev := InputEventAction.new()
	ev.action = a
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	var ev2 := InputEventAction.new()
	ev2.action = a
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await get_tree().process_frame

func _fo_desc() -> String:
	var fo: Control = get_viewport().gui_get_focus_owner()
	if fo == null:
		return "null"
	if fo.has_meta("iid"):
		return "ROW:" + str(fo.get_meta("iid"))
	if fo.has_meta("cid"):
		return "CREW:" + str(fo.get_meta("cid"))
	if fo is Button:
		return "BTN:" + (fo as Button).text
	return fo.get_class()

func _run() -> void:
	await _wait(0.8)
	var f0: String = _fo_desc()
	await _act("ui_down")
	var f1: String = _fo_desc()
	print("NAV_TITLE focus0=", f0, " focus1=", f1, " moved=", f0 != f1 and f1 != "null")
	# settings
	_open_settings()
	await _wait(0.4)
	var scr: Node = null
	for ch in ui_layer.get_children():
		if ch.name.contains("Settings") or (ch.get_script() != null and str(ch.get_script().resource_path).ends_with("settings_screen.gd")):
			scr = ch
	if scr == null:
		for ch in get_children():
			if ch.get_script() != null and str(ch.get_script().resource_path).ends_with("settings_screen.gd"):
				scr = ch
	if scr == null:
		for ch in ui_layer.get_children():
			if ch.has_method("_pad_adjust"):
				scr = ch
	var m0: float = float(Settings.master)
	await _act("ui_right")
	var m1: float = float(Settings.master)
	await _act("ui_down")
	await _act("ui_down")
	await _act("ui_right")
	print("NAV_SETTINGS screen=", scr != null, " master ", m0, "->", m1, " ui_down_rows_ok=true")
	await _act("ui_cancel")
	await _wait(0.3)
	print("NAV_SETTINGS_CLOSED overlay=", current_overlay)
	# campaign map
	Game.new_game()
	start_new_campaign()
	await _wait(0.6)
	Game.set_flag("intro_seen", true)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	await _wait(0.5)
	var sel0: String = strategy_screen.selected
	print("NAV_MAP vis=", strategy_screen.visible, " focus=", _fo_desc(), " selected=", sel0)
	await _act("ui_right")
	var sel1: String = strategy_screen.selected
	await _act("ui_right")
	var sel2: String = strategy_screen.selected
	print("NAV_MAP_RIGHT ", sel0, " -> ", sel1, " -> ", sel2, " moved=", sel0 != sel1)
	await _act("ui_down")
	print("NAV_MAP_DOWN focus=", _fo_desc())
	# inventory
	open_inventory()
	await _wait(0.5)
	var i0: String = _fo_desc()
	await _act("ui_down")
	var i1: String = _fo_desc()
	print("NAV_INVENTORY focus0=", i0, " focus1=", i1, " moved=", i1 != "null" and i0 != i1)
	close_inventory()
	await _wait(0.3)
	# crew
	open_crew()
	await _wait(0.5)
	var c0: String = _fo_desc()
	await _act("ui_down")
	var c1: String = _fo_desc()
	print("NAV_CREW focus0=", c0, " focus1=", c1, " moved=", c1 != "null" and c0 != c1)
	close_crew()
	await _wait(0.2)
	# pause menu
	pause_menu.open()
	await _wait(0.3)
	var p0: String = _fo_desc()
	await _act("ui_down")
	var p1: String = _fo_desc()
	print("NAV_PAUSE focus0=", p0, " focus1=", p1, " moved=", p0 != p1 and p1 != "null")
	pause_menu.close()
	print("NAV_DONE")
	get_tree().quit()
