extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _run() -> void:
	Settings.master = 0.5
	Settings.music = 0.4
	Settings.sfx = 0.6
	Settings.voice = 0.8
	Settings.apply_audio()
	Settings.apply_pad_bindings()
	print("SETTINGS buses master=", snappedf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master")), 0.1), " music=", AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), " sfx_idx=", AudioServer.get_bus_index("SFX"), " voice_idx=", AudioServer.get_bus_index("Voice"))
	# pad remap cycle: jump -> next button, then verify InputMap has it
	Settings.cycle_pad("jump", 1)
	var jb: int = int(Settings.pad["jump"])
	var found: bool = false
	for e in InputMap.action_get_events("jump"):
		if e is InputEventJoypadButton and int(e.button_index) == jb:
			found = true
	print("SETTINGS pad jump=", jb, " applied=", found, " name=", Settings.button_name(jb))
	Settings.cycle_pad("jump", -1)
	# save slots
	Settings.save_slot = 1
	Game.new_game()
	Game.save_game()
	var p1: String = Game.save_path()
	Settings.save_slot = 2
	Game.new_game()
	Game.state["profile"]["level"] = 7
	Game.save_game()
	var p2: String = Game.save_path()
	Settings.save_slot = 1
	var ok1: bool = Game.load_game()
	var lvl1: int = int(Game.state.get("profile", {}).get("level", 0))
	Settings.save_slot = 2
	var ok2: bool = Game.load_game()
	var lvl2: int = int(Game.state.get("profile", {}).get("level", 0))
	print("SETTINGS slots p1=", p1.get_file(), " p2=", p2.get_file(), " load1=", ok1, " lvl1=", lvl1, " load2=", ok2, " lvl2=", lvl2)
	Settings.save_slot = 1
	var scr := SettingsScreen.new()
	ui_layer.add_child(scr)
	await _wait(0.3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/ui_settings.png"))
	print("SETTINGS screen=true")
	get_tree().quit()
