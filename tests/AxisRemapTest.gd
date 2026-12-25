extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _run() -> void:
	await get_tree().create_timer(0.4, true, false, true).timeout
	var d0: String = Settings.axis_name("move_x")
	Settings.cycle_axis("move_x", 1)
	var d1: String = Settings.axis_name("move_x")
	Settings.cycle_axis("move_x", 1)
	var d2: String = Settings.axis_name("move_x")
	Settings.axis_map["move_x"] = {"axis": 2, "inv": true}
	Settings.axis_map["cam_y"] = {"axis": 5, "inv": false}
	Settings.save_settings()
	# clobber in-memory then reload from disk
	Settings.axis_map["move_x"] = {"axis": 0, "inv": false}
	Settings.axis_map["cam_y"] = {"axis": 3, "inv": false}
	Settings.load_settings()
	var moved_ok: bool = int(Settings.axis_entry("move_x").get("axis", -1)) == 2 and bool(Settings.axis_entry("move_x").get("inv", false))
	var cam_ok: bool = int(Settings.axis_entry("cam_y").get("axis", -1)) == 5
	Settings.apply_pad_bindings()
	var joy_axes_on_move: int = 0
	for mv in ["move_left", "move_right", "move_forward", "move_back"]:
		for e in InputMap.action_get_events(mv):
			if e is InputEventJoypadMotion:
				joy_axes_on_move += 1
	# drive settings screen row nav to an axis row
	_open_settings()
	await get_tree().create_timer(0.4, true, false, true).timeout
	var scr: Node = null
	for ch in ui_layer.get_children():
		if ch.has_method("_pad_adjust"):
			scr = ch
	var total: int = scr._rows_left.size() + 2 + Settings.PAD_ACTIONS.size() + Settings.AXIS_ACTIONS.size() if scr != null else -1
	if scr != null:
		scr._sel = scr._rows_left.size() + 2 + Settings.PAD_ACTIONS.size()  # first axis row
		scr._pad_adjust(1)
		scr._pad_adjust(-1)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/settings_axes.png"))
	print("AXIS_REMAP default=", d0, " cycle=", d1, "->", d2, " saved_move_x=", Settings.axis_name("move_x"), " saved_cam_y=", Settings.axis_name("cam_y"), " move_ok=", moved_ok, " cam_ok=", cam_ok, " joy_motion_on_move=", joy_axes_on_move, " ui_rows=", total)
	# restore sane defaults
	Settings.axis_map["move_x"] = {"axis": 0, "inv": false}
	Settings.axis_map["cam_y"] = {"axis": 3, "inv": false}
	Settings.save_settings()
	print("AXIS_REMAP_DONE")
	get_tree().quit()
