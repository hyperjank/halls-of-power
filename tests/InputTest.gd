extends "res://scripts/Main.gd"
## Manual-input path check (no autopilot): camera mouse look, WASD movement, light, heavy,
## dash, special, snack, pause menu and inventory hotkeys, using real Input actions/events.

func _ready() -> void:
	super._ready()
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _snap(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://screenshots/%s.png" % shot_name))
	print("INPUT_SHOT ", shot_name)


func _tap(action: String, hold_frames: int = 3) -> void:
	Input.action_press(action)
	for i in range(hold_frames):
		await get_tree().physics_frame
	Input.action_release(action)
	await get_tree().physics_frame


func _send_action(action: String) -> void:
	# real key events (Main._input handles InputEventKey so the physical TAB/ESC path is exercised)
	var code: int = KEY_ESCAPE if action == "pause_menu" else KEY_TAB
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	var up := InputEventKey.new()
	up.physical_keycode = code
	up.keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame
	await get_tree().process_frame


func _run() -> void:
	start_new_campaign()
	await _wait(0.5)
	Game.set_flag("intro_seen", true)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	start_battle("rm101", false)
	await _wait(2.5)
	var p = battle.player
	print("INPUT start autoplay=", battle.autoplay, " mouse_captured=", Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED, " pos=", p.global_position, " enemies=", battle.enemies_alive())

	# camera look via mouse motion
	var yaw0: float = p.cam_yaw
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(140, 20)
	mm.position = Vector2(640, 360)
	Input.parse_input_event(mm)
	await _wait(0.2)
	print("INPUT mouse yaw ", snappedf(yaw0, 0.001), " -> ", snappedf(p.cam_yaw, 0.001), " pitch=", snappedf(p.cam_pitch, 0.001), " ok=", absf(p.cam_yaw - yaw0) > 0.05)

	# WASD movement
	var pos0: Vector3 = p.global_position
	Input.action_press("move_forward")
	await _wait(0.8)
	Input.action_release("move_forward")
	await _wait(0.15)
	var moved: float = p.global_position.distance_to(pos0)
	print("INPUT move_forward distance=%.2f pos=%s ok=%s" % [moved, str(p.global_position), str(moved > 1.0)])

	# light attack
	await _tap("attack")
	print("INPUT light atk_state=", p.atk_state, " want=", Player.Atk.LIGHT, " ok=", p.atk_state == Player.Atk.LIGHT)
	await _wait(0.6)

	# heavy attack
	await _tap("heavy_attack")
	print("INPUT heavy atk_state=", p.atk_state, " want=", Player.Atk.HEAVY, " ok=", p.atk_state == Player.Atk.HEAVY)
	await _wait(0.9)

	# dash
	await _tap("dash", 2)
	print("INPUT dash dash_t=%.2f cd=%.2f ok=%s" % [p.dash_t, p.dash_cd, str(p.dash_cd > 0.0)])
	await _wait(0.6)

	# special
	p.hype = float(p.stats.hype_max)
	var cost: float = float(p.stats.special_cost)
	await _tap("special_attack")
	print("INPUT special atk_state=", p.atk_state, " want=", Player.Atk.SPECIAL, " hype=", snappedf(p.hype, 0.1), " cost=", cost, " ok=", p.atk_state == Player.Atk.SPECIAL and p.hype <= float(p.stats.hype_max) - cost + 0.1)
	await _snap("input_special")
	await _wait(1.4)

	# snack
	p.hp = 20.0
	p.heal_cd = 0.0
	var snacks0: int = p.snacks_left
	await _tap("heal")
	print("INPUT heal hp=%.1f snacks %d -> %d ok=%s" % [p.hp, snacks0, p.snacks_left, str(p.hp > 20.0 and p.snacks_left == snacks0 - 1)])
	await _wait(0.4)

	# pause hotkey
	await _send_action("pause_menu")
	await _wait(0.3)
	print("INPUT pause overlay='", current_overlay, "' paused=", get_tree().paused, " visible=", pause_menu.visible)
	await _snap("input_pause")
	await _send_action("pause_menu")
	await _wait(0.3)
	print("INPUT resume overlay='", current_overlay, "' paused=", get_tree().paused, " captured=", Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED)

	# inventory hotkey while in battle
	await _send_action("inventory")
	await _wait(0.4)
	print("INPUT inventory overlay='", current_overlay, "' paused=", get_tree().paused, " visible=", inventory_ui.visible)
	await _snap("input_inventory_in_battle")
	await _send_action("inventory")
	await _wait(0.3)
	print("INPUT inventory close overlay='", current_overlay, "' paused=", get_tree().paused, " captured=", Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED)

	# move player next to an enemy, attack with real input, and confirm damage combo increments
	var target = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.dead:
			target = e
			break
	if target != null:
		p.global_position = target.global_position + Vector3(1.5, 0.02, 0.0)
		await get_tree().physics_frame
		var hp0: float = target.hp
		await _tap("attack")
		await _wait(0.5)
		print("INPUT hit_test target_hp %.1f -> %.1f combo=%d ok=%s" % [hp0, target.hp if is_instance_valid(target) else -1.0, battle.combo_count, str(battle.combo_count > 0 or (is_instance_valid(target) and target.hp < hp0))])
		await _snap("input_combat")
	print("INPUT_DONE")
	get_tree().quit()
