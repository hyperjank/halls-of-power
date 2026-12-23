extends "res://scripts/Main.gd"
## UI flow checks: ending card, map after ending, Mystery Locker popup, inventory open/close,
## title Continue round-trip. Uses real Main + UI methods.

func _ready() -> void:
	super._ready()
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _snap(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://screenshots/ui_%s.png" % shot_name))
	print("UIFLOW_SHOT ", shot_name)


func _run() -> void:
	# fresh campaign, then simulate a completed one
	start_new_campaign()
	await _wait(0.6)
	Game.set_flag("intro_seen", true)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	for tid in GameData.territory_order:
		Game.capture_territory(str(tid))
	Game.gain_money(800)
	Game.gain_xp(2600)
	Game.record_battle_stats(37, 4280.0, false)
	Game.state["stats"]["loot_found"] = 19
	Game.state["playtime"] = 615.0
	Game.save_game()
	print("UIFLOW state owned=", Game.owned_count(), " ending_seen=", Game.get_flag("ending_seen", false))
	_show_ending()
	await _wait(0.8)
	await _snap("ending")
	print("UIFLOW ending screen=", screen, " visible=", ending_screen.visible)
	ending_screen.keep_playing_requested.emit()
	await _wait(0.8)
	await _snap("complete_map")
	print("UIFLOW after ending screen=", screen, " owned=", Game.owned_count(), " ending_seen=", Game.get_flag("ending_seen", false), " overlay=", current_overlay)

	# Mystery Locker popup
	strategy_screen.select("rm101")
	await _wait(0.2)
	var money_before: int = Game.money()
	strategy_screen._open_locker()
	await _wait(0.6)
	await _snap("locker_popup")
	print("UIFLOW locker modal=", strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer), " money ", money_before, " -> ", Game.money(), " cost=", Game.mystery_locker_cost())
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	await _wait(0.2)

	# inventory open / close on the map
	open_inventory()
	await _wait(0.6)
	await _snap("inventory_rich")
	print("UIFLOW inventory overlay=", current_overlay, " paused=", get_tree().paused, " visible=", inventory_ui.visible, " inv=", Game.inventory().size())
	close_inventory()
	await _wait(0.3)
	print("UIFLOW inventory closed overlay='", current_overlay, "' paused=", get_tree().paused, " visible=", inventory_ui.visible)

	# title -> continue round-trip
	show_title()
	await _wait(0.6)
	await _snap("title_with_save")
	print("UIFLOW title continue_text=", title_screen.btn_continue.text, " disabled=", title_screen.btn_continue.disabled)
	title_screen.btn_continue.pressed.emit()
	await _wait(0.8)
	print("UIFLOW continue -> screen=", screen, " owned=", Game.owned_count(), " level=", Game.level())
	get_tree().quit()
