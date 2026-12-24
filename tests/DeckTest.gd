extends "res://scripts/Main.gd"
## Steam Deck regression: gamepad input bindings, title UI focus, fullscreen toggle.

func _has_joy_button(action: String, button: int) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton and int(e.button_index) == button:
			return true
	return false

func _has_joy_axis(action: String, axis: int) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadMotion and int(e.axis) == axis:
			return true
	return false

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _run() -> void:
	await _wait(0.5)
	print("DECK bindings jump_A=", _has_joy_button("jump", JOY_BUTTON_A),
		" attack_RT=", _has_joy_axis("attack", JOY_AXIS_TRIGGER_RIGHT),
		" heavy_X=", _has_joy_button("heavy_attack", JOY_BUTTON_X),
		" special_Y=", _has_joy_button("special_attack", JOY_BUTTON_Y),
		" dash_B=", _has_joy_button("dash", JOY_BUTTON_B),
		" sprint_LT=", _has_joy_axis("sprint", JOY_AXIS_TRIGGER_LEFT),
		" heelys_L3=", _has_joy_button("heelys", JOY_BUTTON_LEFT_STICK),
		" heal_LB=", _has_joy_button("heal", JOY_BUTTON_LEFT_SHOULDER),
		" interact_RB=", _has_joy_button("interact", JOY_BUTTON_RIGHT_SHOULDER),
		" move_axis=", _has_joy_axis("move_left", JOY_AXIS_LEFT_X),
		" ui_accept_A=", _has_joy_button("ui_accept", JOY_BUTTON_A))
	_last_input_gamepad = true
	_gamepad_focus_t = 0.0
	await _wait(0.4)
	var fo: Control = get_viewport().gui_get_focus_owner()
	var fo_txt := ""
	if fo is Button:
		fo_txt = (fo as Button).text
	print("DECK title_focus=", fo != null, " text='", fo_txt, "'")
	var m0: int = DisplayServer.window_get_mode()
	_toggle_fullscreen()
	await _wait(0.25)
	var m1: int = DisplayServer.window_get_mode()
	print("DECK fullscreen_toggle before=", m0, " after=", m1, " changed=", m1 != m0)
	_toggle_fullscreen()
	await _wait(0.2)
	print("DECK deck_detected=", _is_steam_deck())
	print("DECK_DONE")
	get_tree().quit()

func _ready() -> void:
	super._ready()
	call_deferred("_run")
