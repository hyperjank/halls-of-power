extends "res://scripts/Main.gd"
## Quick HUD capture in a live autoplay battle (for enemy health bars / combo / HUD verification).

func _ready() -> void:
	super._ready()
	call_deferred("_run")


func _run() -> void:
	start_new_campaign()
	await get_tree().create_timer(0.5, true, false, true).timeout
	Game.set_flag("intro_seen", true)
	if strategy_screen.modal_layer != null and is_instance_valid(strategy_screen.modal_layer):
		strategy_screen._close_modal()
	start_battle("rm101", true)
	await get_tree().create_timer(9.0, true, false, true).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://screenshots/hud_clash.png"))
	var damaged := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.dead and e.hp < e.max_hp:
			damaged += 1
	print("HUDSHOT enemies=", get_tree().get_nodes_in_group("enemies").size(), " damaged=", damaged, " combo=", battle.combo_count, " hype=", battle.player.hype)
	get_tree().quit()
