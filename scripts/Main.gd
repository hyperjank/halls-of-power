extends Node
## Main - top-level flow between Title, Campaign Map, Tactical Battle, Result, Ending
## and the overlay stack (inventory / pause). Also builds the 3D title diorama and
## handles global hotkeys.

var world_root: Node3D
var ui_layer: CanvasLayer

var title_screen: TitleScreen
var strategy_screen: StrategyScreen
var result_screen: ResultScreen
var pause_menu: PauseMenu
var ending_screen: EndingScreen
var inventory_ui: InventoryUI
var crew_ui: CrewUI

var battle: BattleController
var title_world: Node3D
var title_cam: Camera3D
var title_player: CharacterModel
var title_models: Array = []
var _title_anim_t: float = 0.0
var _title_combo: int = 0

var screen: String = "title"          # title | strategy | battle | ending
var current_overlay: String = ""      # "" | inventory | pause | result
var _inventory_return: String = ""    # where to go back to when inventory closes
var _crew_return: String = ""         # "" | pause
var _last_territory: String = ""
var _result_mode: String = ""         # victory | defeat
var _pending_chapter: int = 0
var _pending_campaign_complete: bool = false
var _pending_ending: bool = false

# dev / automation switches
var autoplay_battles: bool = false
var dev_battle: String = ""
var dev_screen: String = ""
var dev_autostart: bool = false
var dev_shot_name: String = ""
var dev_shot_delay: float = 1.8
var _force_fullscreen: bool = false
var _force_windowed: bool = false
var _last_input_gamepad: bool = false
var _gamepad_focus_t: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	_last_input_gamepad = Input.get_connected_joypads().size() > 0
	var scr_size: Vector2i = DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var small_panel: bool = (scr_size == Vector2i(1280, 800) or scr_size == Vector2i(800, 1280))
	if not _force_windowed and (_force_fullscreen or small_panel or _is_steam_deck() or OS.get_environment("HOP_FULLSCREEN") == "1"):
		_force_fullscreen = true
		call_deferred("_apply_fullscreen")
	elif scr_size.x > 0:
		DisplayServer.window_set_size(Vector2i(1280, 720))
		DisplayServer.window_set_position(Vector2i(maxi(0, (scr_size.x - 1280) / 2), maxi(0, (scr_size.y - 720) / 2)))
	_build_world()
	_build_ui()
	show_title()
	if dev_battle != "":
		Game.new_game()
		call_deferred("start_battle", dev_battle)
	elif dev_screen == "strategy":
		Game.new_game()
		Game.set_flag("intro_seen", true)
		_enter_campaign(false, "")
	elif dev_screen == "intro":
		Game.new_game()
		_enter_campaign(true, "")
	elif dev_screen == "inventory":
		Game.new_game()
		Game.set_flag("intro_seen", true)
		_enter_campaign(false, "")
		call_deferred("open_inventory")
	if dev_shot_name != "":
		call_deferred("_dev_capture")


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--autoplay":
			autoplay_battles = true
		elif a.begins_with("--dev-battle="):
			dev_battle = a.split("=", true, 1)[1]
			autoplay_battles = true
		elif a.begins_with("--dev-screen="):
			dev_screen = a.split("=", true, 1)[1]
		elif a.begins_with("--dev-shot="):
			dev_shot_name = a.split("=", true, 1)[1]
		elif a.begins_with("--dev-delay="):
			dev_shot_delay = float(a.split("=", true, 1)[1])
		elif a == "--fullscreen":
			_force_fullscreen = true
		elif a == "--windowed":
			_force_windowed = true


func _is_steam_deck() -> bool:
	if OS.get_environment("SteamDeck") == "1" or OS.get_environment("STEAM_DECK") == "1":
		return true
	for path in ["/sys/class/dmi/id/product_name", "/sys/class/dmi/id/board_name", "/sys/class/dmi/id/sys_vendor"]:
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var txt: String = f.get_as_text().strip_edges().to_lower()
			f.close()
			if txt.find("jupiter") >= 0 or txt.find("galileo") >= 0 or txt.find("steam deck") >= 0 or txt.find("valve") >= 0:
				return true
	return false


func _apply_fullscreen() -> void:
	var scr: int = DisplayServer.window_get_current_screen()
	var ss: Vector2i = DisplayServer.screen_get_size(scr)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	await get_tree().process_frame
	await get_tree().process_frame
	var ok: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if not ok:
		# Gamescope / some compositors refuse exclusive fullscreen: use a borderless window
		# covering the whole screen instead.
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(ss)
	print("HOP_DISPLAY fullscreen=", 1 if ok else 0, " borderless=", 1 if not ok else 0, " mode=", DisplayServer.window_get_mode(), " size=", DisplayServer.window_get_size(), " screen=", ss)


func _toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_size(Vector2i(1280, 720))
	else:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		_apply_fullscreen()
	print("HOP_DISPLAY fullscreen=", 1 if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else 0, " size=", DisplayServer.window_get_size())


func _active_ui_root() -> Control:
	if current_overlay == "inventory":
		return inventory_ui
	if current_overlay == "crew":
		return crew_ui
	if current_overlay == "pause":
		return pause_menu
	if current_overlay == "result":
		return result_screen
	if screen == "ending":
		return ending_screen
	if screen == "title":
		return title_screen
	if screen == "strategy":
		return strategy_screen
	return null


func _focus_first_button(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if node is Control and not (node as Control).is_visible_in_tree():
		return false
	for c in node.get_children():
		if c is BaseButton:
			var b: BaseButton = c as BaseButton
			if b.is_visible_in_tree() and not b.disabled and b.focus_mode != Control.FOCUS_NONE:
				b.grab_focus()
				return true
		if _focus_first_button(c):
			return true
	return false


func _build_world() -> void:
	var __ver: String = str(ProjectSettings.get_setting("application/config/version", "dev"))
	get_window().title = "HALLS OF POWER v%s" % __ver
	world_root = Node3D.new()
	world_root.name = "WorldRoot"
	add_child(world_root)


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UILayer"
	ui_layer.layer = 10
	add_child(ui_layer)

	title_screen = TitleScreen.new()
	title_screen.name = "TitleScreen"
	ui_layer.add_child(title_screen)
	title_screen.new_game_requested.connect(start_new_campaign)
	title_screen.continue_game_requested.connect(continue_campaign)
	title_screen.ng_plus_requested.connect(_on_ng_plus_requested)
	title_screen.medals_requested.connect(_open_medal_gallery)
	title_screen.settings_requested.connect(_open_settings)
	title_screen.quit_requested.connect(func(): get_tree().quit())

	strategy_screen = StrategyScreen.new()
	strategy_screen.name = "StrategyScreen"
	ui_layer.add_child(strategy_screen)
	strategy_screen.deploy_requested.connect(func(tid): start_battle(tid))
	strategy_screen.inventory_requested.connect(open_inventory)
	strategy_screen.crew_requested.connect(open_crew)
	strategy_screen.title_requested.connect(func():
		Game.save_game()
		show_title()
	)

	result_screen = ResultScreen.new()
	result_screen.name = "ResultScreen"
	ui_layer.add_child(result_screen)
	result_screen.continue_requested.connect(_on_result_continue)
	result_screen.retry_requested.connect(_on_result_retry)
	result_screen.retreat_requested.connect(_on_result_retreat)
	result_screen.title_requested.connect(func():
		_cleanup_battle()
		show_title()
	)

	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	ui_layer.add_child(pause_menu)
	pause_menu.resume_requested.connect(_resume_from_pause)
	pause_menu.inventory_requested.connect(func():
		pause_menu.close()
		current_overlay = ""
		open_inventory(true)
	)
	pause_menu.abandon_requested.connect(_abandon_battle)
	pause_menu.title_requested.connect(func():
		Game.save_game()
		_cleanup_battle()
		show_title()
	)

	ending_screen = EndingScreen.new()
	ending_screen.name = "EndingScreen"
	ui_layer.add_child(ending_screen)
	ending_screen.visible = false
	ending_screen.keep_playing_requested.connect(_on_ending_keep_playing)
	ending_screen.title_requested.connect(func():
		Game.set_flag("ending_seen", true)
		Game.save_game()
		ending_screen.visible = false
		screen = "title"
		show_title()
	)

	inventory_ui = InventoryUI.new()
	inventory_ui.name = "InventoryUI"
	ui_layer.add_child(inventory_ui)
	inventory_ui.closed.connect(close_inventory)

	crew_ui = CrewUI.new()
	crew_ui.name = "CrewUI"
	ui_layer.add_child(crew_ui)
	crew_ui.visible = false
	crew_ui.closed.connect(close_crew)


func _ensure_title_world() -> void:
	if title_world != null:
		return
	title_world = _build_title_diorama()
	world_root.add_child(title_world)


func _build_title_diorama() -> Node3D:
	var w := Node3D.new()
	w.name = "TitleDiorama"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = Assets.tex("sky")
	sky.sky_material = pano
	env.sky = sky
	env.ambient_light_color = Color(0.75, 0.78, 0.86)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	w.add_child(we)

	# floor, brick wall and a few glowing windows
	var floor := GeoBuilder.new()
	floor.add_floor(-4, 18, -4.2, 8.5, 0, Color.WHITE, 0.42)
	w.add_child(floor.commit("floor_linoleum", {}))
	var wall := GeoBuilder.new()
	wall.add_box(Vector3(6.5, 2.7, -3.9), Vector3(21, 5.4, 0.5), Color.WHITE, 0.5)
	wall.add_box(Vector3(6.5, 5.55, -3.85), Vector3(21.2, 0.35, 0.75), Color(0.42, 0.3, 0.24), 0.5)
	w.add_child(wall.commit("wall_brick", {}))
	var glow := GeoBuilder.new()
	glow.add_box(Vector3(11.4, 2.7, -3.6), Vector3(2.3, 1.8, 0.1), Color(0.78, 0.92, 1.0), 1.0)
	glow.add_box(Vector3(13.7, 2.7, -3.6), Vector3(1.9, 1.8, 0.1), Color(0.78, 0.92, 1.0), 1.0)
	# door on the far left as a bright rectangle
	glow.add_box(Vector3(1.1, 1.15, -3.6), Vector3(1.3, 2.3, 0.1), Color(1.0, 0.86, 0.55), 1.0)
	w.add_child(glow.commit("window_pane", {"emission": 0.55, "affine": 0.0}))
	var trim := GeoBuilder.new()
	var fc := Color(0.95, 0.94, 0.9)
	for wx in [11.4, 13.7]:
		trim.add_box(Vector3(wx, 2.7 + 0.96, -3.5), Vector3(2.6, 0.12, 0.1), fc)
		trim.add_box(Vector3(wx, 2.7 - 0.96, -3.5), Vector3(2.6, 0.12, 0.1), fc)
		trim.add_box(Vector3(wx, 2.7, -3.5), Vector3(0.1, 1.9, 0.1), fc)
	trim.add_box(Vector3(1.1, 2.35, -3.5), Vector3(1.6, 0.12, 0.1), fc)
	trim.add_box(Vector3(0.35, 1.2, -3.5), Vector3(0.12, 2.5, 0.1), fc)
	trim.add_box(Vector3(1.85, 1.2, -3.5), Vector3(0.12, 2.5, 0.1), fc)
	w.add_child(trim.commit("wood", {}))

	# props (front faces -Z, so rotate 180 to face the camera)
	for p in [["locker_bank", 4.1, -3.25, 180.0], ["locker_bank", 5.35, -3.25, 180.0], ["locker_bank", 6.6, -3.25, 180.0],
			["vending_machine", 8.3, -3.15, 180.0], ["trophy_case", 9.85, -3.35, 180.0], ["trash_can", 7.3, -2.5, 0.0],
			["planter", 12.5, -2.3, 0.0, 0.0, 1.25], ["desk", 10.0, 2.6, 200.0], ["desk", 11.3, 2.2, 250.0]]:
		var n := Assets.spawn_prop(str(p[0]), {})
		n.position = Vector3(float(p[1]), float(p[4]) if p.size() > 4 else 0.0, float(p[2]))
		n.rotation.y = deg_to_rad(float(p[3]))
		if p.size() > 4:
			n.scale = Vector3.ONE * float(p[5])
		w.add_child(n)

	# school sign
	var sign := Label3D.new()
	sign.text = "PINECREST MIDDLE SCHOOL"
	sign.font = Assets.font("pixel_bold")
	sign.font_size = 64
	sign.pixel_size = 0.0108
	sign.modulate = Color(1.0, 0.86, 0.45)
	sign.outline_size = 14
	sign.outline_modulate = Color(0.18, 0.08, 0.05, 1.0)
	sign.shaded = false
	sign.position = Vector3(7.3, 4.35, -3.5)
	w.add_child(sign)

	# cast
	var specs := [
		["player", Vector3(6.75, 0, 0.8), PI - 0.12, 1.0, "meterstick", "hero"],
		["hall_monitor", Vector3(7.9, 0, 0.2), PI + 0.28, 1.02, "ruler", "enemy"],
		["bully", Vector3(9.05, 0, 0.75), PI - 0.22, 1.12, "dodgeball", "enemy"],
		["dodgeballer", Vector3(5.65, 0, 0.05), PI + 0.18, 0.98, "spork", "enemy"],
		["leader_principal", Vector3(10.3, 0, 0.2), PI - 0.15, 1.18, "hallpass", "boss"],
	]
	for s in specs:
		var m := CharacterModel.new()
		m.setup(str(s[0]), float(s[3]), str(s[4]))
		m.position = s[1]
		m.rotation.y = float(s[2])
		w.add_child(m)
		title_models.append(m)
		if s[5] == "hero":
			title_player = m
	title_player.play_attack(0, 0.62)

	title_cam = Camera3D.new()
	title_cam.fov = 46.0
	title_cam.near = 0.1
	title_cam.far = 120.0
	title_cam.current = true
	w.add_child(title_cam)
	title_cam.look_at_from_position(Vector3(5.8, 2.25, 6.9), Vector3(6.2, 1.28, 0.0))
	return w


# ------------------------------------------------------------------ flow
func show_title() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	_cleanup_battle()
	_force_close_overlays()
	screen = "title"
	current_overlay = ""
	title_screen.visible = true
	title_screen.refresh()
	strategy_screen.visible = false
	result_screen.visible = false
	pause_menu.close()
	ending_screen.visible = false
	inventory_ui.visible = false
	_ensure_title_world()
	world_root.visible = true
	title_world.visible = true
	if title_cam != null:
		title_cam.current = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	Audio.play_music("campaign", 0.7, false)


func start_new_campaign() -> void:
	Game.new_game()
	_enter_campaign(true, "")


func _open_settings() -> void:
	if current_overlay != "":
		return
	current_overlay = "settings"
	var scr := SettingsScreen.new()
	ui_layer.add_child(scr)
	scr.closed.connect(func():
		current_overlay = ""
		title_screen.refresh()
	)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if screen in ["strategy", "battle", "result"] and not Game.state.is_empty():
			Game.save_game()


func _open_medal_gallery() -> void:
	if current_overlay != "":
		return
	current_overlay = "medals"
	var gal := MedalGallery.new()
	ui_layer.add_child(gal)
	gal.closed.connect(func():
		current_overlay = ""
		title_screen.refresh()
	)


func _on_ng_plus_requested() -> void:
	Game.start_ng_plus()
	_enter_campaign(false, "rm101")


func continue_campaign() -> void:
	if Game.load_game():
		_enter_campaign(false, Game.next_recommended())


func _enter_campaign(new_game: bool, prefer: String) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	_cleanup_battle()
	_force_close_overlays()
	screen = "strategy"
	current_overlay = ""
	title_screen.visible = false
	result_screen.visible = false
	pause_menu.close()
	ending_screen.visible = false
	inventory_ui.visible = false
	if title_world != null:
		title_world.visible = false
	strategy_screen.visible = true
	world_root.visible = false
	title_cam = title_cam  # keep for later
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var focus: String = prefer
	if focus == "":
		focus = Game.next_recommended()
		if focus == "":
			focus = "rm101"
	strategy_screen.open(focus)
	Audio.play_music("campaign", 0.6, false)
	if new_game and not bool(Game.get_flag("intro_seen", false)):
		call_deferred("_deferred_story_intro")
	elif not new_game and Game.campaign_complete() and not bool(Game.get_flag("ending_seen", false)):
		# Player quit during the ending card: show it on the next Continue.
		call_deferred("_deferred_resume_ending")


func _deferred_story_intro() -> void:
	if bool(Game.get_flag("intro_seen", false)):
		return
	if screen == "strategy" and not _is_any_overlay_open():
		strategy_screen.show_story_intro()


func _deferred_resume_ending() -> void:
	if screen == "strategy" and not _is_any_overlay_open():
		_show_ending()


func _is_any_overlay_open() -> bool:
	if current_overlay != "":
		return true
	return strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer)


func start_battle(tid: String, p_autoplay = null) -> void:
	var use_autoplay: bool = autoplay_battles if p_autoplay == null else bool(p_autoplay)
	if not use_autoplay and ResourceLoader.exists("res://scripts/ui/cutscene_screen.gd"):
		var ckey: String = CutsceneScreen.pick_for_territory(tid)
		if ckey != "" and not Game.has_seen_cutscene(ckey):
			Game.mark_cutscene(ckey)
			var scr := CutsceneScreen.new()
			ui_layer.add_child(scr)
			scr.setup(ckey)
			scr.closed.connect(func(): start_battle(tid, p_autoplay))
			return
	get_tree().paused = false
	Engine.time_scale = 1.0
	_force_close_overlays()
	_cleanup_battle()
	screen = "battle"
	current_overlay = ""
	_last_territory = tid
	title_screen.visible = false
	strategy_screen.visible = false
	result_screen.visible = false
	ending_screen.visible = false
	inventory_ui.visible = false
	pause_menu.close()
	if title_world != null:
		title_world.visible = false
	world_root.visible = true
	battle = BattleController.new()
	battle.name = "Battle"
	world_root.add_child(battle)
	battle.battle_won.connect(_on_battle_won)
	battle.battle_lost.connect(_on_battle_lost)
	battle.start(tid, use_autoplay)


func _cleanup_battle() -> void:
	if battle != null and is_instance_valid(battle):
		if battle.battle_won.is_connected(_on_battle_won):
			battle.battle_won.disconnect(_on_battle_won)
		if battle.battle_lost.is_connected(_on_battle_lost):
			battle.battle_lost.disconnect(_on_battle_lost)
		world_root.remove_child(battle)
		battle.queue_free()
	battle = null
	Engine.time_scale = 1.0
	get_tree().paused = false


func _on_battle_won(summary: Dictionary) -> void:
	if screen != "battle":
		return
	_result_mode = "victory"
	current_overlay = "result"
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_pending_chapter = int((summary.get("chapter", {}) as Dictionary).get("id", 0)) if summary.get("chapter", {}) is Dictionary else 0
	_pending_campaign_complete = bool(summary.get("campaign_complete", false))
	_pending_ending = _pending_campaign_complete and not bool(Game.get_flag("ending_seen", false))
	result_screen.open_victory(summary)
	result_screen.visible = true
	result_screen.move_to_front()


func _on_battle_lost(summary: Dictionary) -> void:
	if screen != "battle":
		return
	_result_mode = "defeat"
	current_overlay = "result"
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	result_screen.open_defeat(summary)
	result_screen.visible = true
	result_screen.move_to_front()


func _on_result_continue() -> void:
	get_tree().paused = false
	if _result_mode == "victory":
		var chapter: int = _pending_chapter
		_pending_chapter = 0
		var complete: bool = _pending_campaign_complete
		var do_ending: bool = _pending_ending
		_cleanup_battle()
		if do_ending:
			_show_ending()
			return
		_enter_campaign(false, Game.next_recommended())
		if chapter > 0:
			call_deferred("_deferred_chapter", chapter)
	else:
		_cleanup_battle()
		_enter_campaign(false, Game.next_recommended())


func _deferred_chapter(grade_id: int) -> void:
	if screen == "strategy" and not _is_any_overlay_open():
		strategy_screen.show_chapter_intro(grade_id)


func _on_result_retry() -> void:
	get_tree().paused = false
	var tid: String = _last_territory
	_cleanup_battle()
	start_battle(tid)


func _on_result_retreat() -> void:
	get_tree().paused = false
	_cleanup_battle()
	_enter_campaign(false, Game.next_recommended())


func _show_ending() -> void:
	if ResourceLoader.exists("res://scripts/ui/cutscene_screen.gd") and not Game.has_seen_cutscene("ending"):
		Game.mark_cutscene("ending")
		var cs := CutsceneScreen.new()
		ui_layer.add_child(cs)
		cs.setup("ending")
		cs.closed.connect(_show_ending)
		return
	get_tree().paused = true
	screen = "ending"
	current_overlay = ""
	result_screen.visible = false
	strategy_screen.visible = false
	ending_screen.refresh()
	ending_screen.visible = true
	ending_screen.move_to_front()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	Audio.play_music("campaign", 0.8, true)


func _on_ending_keep_playing() -> void:
	Game.set_flag("ending_seen", true)
	Game.save_game()
	ending_screen.visible = false
	_enter_campaign(false, Game.next_recommended())


# ------------------------------------------------------------------ overlays
func open_inventory(from_pause: bool = false) -> void:
	if screen == "title" or screen == "ending":
		return
	if current_overlay == "inventory":
		return
	if current_overlay == "result":
		_inventory_return = "result"
		result_screen.visible = false
	elif current_overlay == "pause" or from_pause:
		_inventory_return = "pause"
		pause_menu.close()
	elif current_overlay == "":
		_inventory_return = ""
	else:
		return
	current_overlay = "inventory"
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	inventory_ui.visible = true
	inventory_ui.move_to_front()
	inventory_ui.open()


func close_inventory() -> void:
	if current_overlay != "inventory":
		return
	inventory_ui.visible = false
	var ret: String = _inventory_return
	_inventory_return = ""
	if ret == "result":
		current_overlay = "result"
		get_tree().paused = true
		result_screen.visible = true
		result_screen.move_to_front()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	elif ret == "pause":
		current_overlay = "pause"
		get_tree().paused = true
		pause_menu.open()
		pause_menu.move_to_front()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		current_overlay = ""
		get_tree().paused = false
		if screen == "battle" and battle != null and not battle.autoplay:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if screen == "strategy":
			strategy_screen.queue_redraw()


# ------------------------------------------------------------------ crew overlay
func open_crew() -> void:
	if screen == "title" or screen == "ending":
		return
	if current_overlay == "crew":
		return
	if current_overlay == "pause":
		_crew_return = "pause"
		pause_menu.close()
	elif current_overlay == "":
		_crew_return = ""
	else:
		return
	current_overlay = "crew"
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	crew_ui.visible = true
	crew_ui.move_to_front()
	crew_ui.open()


func close_crew() -> void:
	if current_overlay != "crew":
		return
	crew_ui.visible = false
	var ret: String = _crew_return
	_crew_return = ""
	if ret == "pause":
		current_overlay = "pause"
		get_tree().paused = true
		pause_menu.open()
		pause_menu.move_to_front()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		current_overlay = ""
		get_tree().paused = false
		if screen == "battle" and battle != null and not battle.autoplay:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if screen == "strategy":
			strategy_screen.queue_redraw()


func _open_pause() -> void:
	if screen != "battle" or battle == null or current_overlay != "":
		return
	current_overlay = "pause"
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	pause_menu.open()
	pause_menu.move_to_front()


func _resume_from_pause() -> void:
	if current_overlay != "pause":
		return
	pause_menu.close()
	current_overlay = ""
	get_tree().paused = false
	if battle != null and not battle.autoplay:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _abandon_battle() -> void:
	get_tree().paused = false
	pause_menu.close()
	current_overlay = ""
	Game.save_game()
	_cleanup_battle()
	_enter_campaign(false, Game.next_recommended())


func _force_close_overlays() -> void:
	if strategy_screen != null and is_instance_valid(strategy_screen):
		strategy_screen.close_modal()
	if inventory_ui != null:
		inventory_ui.visible = false
	if pause_menu != null:
		pause_menu.close()
	if result_screen != null:
		result_screen.visible = false
	if ending_screen != null:
		ending_screen.visible = false
	if crew_ui != null:
		crew_ui.visible = false
	_inventory_return = ""
	_crew_return = ""
	current_overlay = ""


# ------------------------------------------------------------------ input & frame loop
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_last_input_gamepad = true
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		_last_input_gamepad = false
	# fullscreen toggle: F11 or Alt+Enter
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F11 or (event.alt_pressed and (event.keycode == KEY_ENTER or event.physical_keycode == KEY_ENTER)):
			_toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
	# gamepad: Start toggles pause, B closes the active menu overlay
	if event is InputEventJoypadButton and event.pressed and not event.echo:
		if event.button_index == JOY_BUTTON_START:
			_handle_escape_key()
			get_viewport().set_input_as_handled()
			return
		if event.button_index == JOY_BUTTON_B and current_overlay in ["inventory", "crew", "pause"]:
			_handle_escape_key()
			get_viewport().set_input_as_handled()
			return
		if event.button_index == JOY_BUTTON_BACK and current_overlay == "" and (screen == "strategy" or screen == "battle"):
			_handle_inventory_key()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("inventory"):
			_handle_inventory_key()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("pause_menu"):
			_handle_escape_key()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("screenshot"):
			save_manual_screenshot()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_C:
			_handle_crew_key()
			get_viewport().set_input_as_handled()


func _handle_inventory_key() -> void:
	if current_overlay == "inventory":
		close_inventory()
	elif current_overlay == "":
		if screen == "strategy" or screen == "battle":
			open_inventory()
	elif current_overlay == "pause":
		pause_menu.close()
		current_overlay = ""
		open_inventory(true)
	# in "result" overlay, use the GEAR button; hotkey is intentionally ignored to avoid accidental pauses


func _handle_crew_key() -> void:
	if current_overlay == "crew":
		close_crew()
	elif current_overlay == "pause":
		open_crew()
	elif current_overlay == "":
		if screen == "strategy" or screen == "battle":
			open_crew()


func _handle_escape_key() -> void:
	if current_overlay == "inventory":
		close_inventory()
	elif current_overlay == "crew":
		close_crew()
	elif current_overlay == "pause":
		_resume_from_pause()
	elif current_overlay == "" and screen == "battle":
		_open_pause()
	elif current_overlay == "result" and _result_mode == "victory":
		# Escape on the victory screen is the same as continue
		pass


func _process(delta: float) -> void:
	if screen == "title" and title_world != null and title_world.visible:
		_title_anim_t += delta
		if title_cam != null:
			var sway: float = sin(_title_anim_t * 0.35) * 0.22
			title_cam.position = Vector3(5.8 + sway, 2.25 + sin(_title_anim_t * 0.5) * 0.06, 6.9)
			title_cam.look_at(Vector3(6.2, 1.28, 0.0))
		if title_player != null and not title_player.is_attacking():
			# every couple of seconds the hero takes a practice swing
			if fmod(_title_anim_t, 2.8) < delta * 1.5:
				_title_combo = (_title_combo + 1) % 3
				title_player.play_attack(_title_combo, 0.55)
	if _last_input_gamepad:
		_gamepad_focus_t -= delta
		var fo: Control = get_viewport().gui_get_focus_owner()
		if _gamepad_focus_t <= 0.0 and (fo == null or not is_instance_valid(fo) or not fo.is_visible_in_tree()):
			_gamepad_focus_t = 0.15
			var root: Control = _active_ui_root()
			if root != null:
				_focus_first_button(root)


func save_manual_screenshot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return
	var dir := "user://screenshots"
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path: String = "%s/halls_%s.png" % [dir, stamp]
	img.save_png(path)
	print("SCREENSHOT_SAVED ", ProjectSettings.globalize_path(path))


func _dev_capture() -> void:
	await get_tree().create_timer(dev_shot_delay, true, false, true).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://screenshots/%s.png" % dev_shot_name))
	print("DEV_SHOT ", dev_shot_name)
	get_tree().quit()
