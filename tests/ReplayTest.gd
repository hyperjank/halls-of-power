extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _run() -> void:
	Game.new_game()
	print("REPLAY before=", Game.active_modifier)
	Game.cycle_modifier()
	print("REPLAY cycle1=", Game.active_modifier)
	Game.cycle_modifier()
	print("REPLAY cycle2=", Game.active_modifier)
	Game.cycle_modifier()
	print("REPLAY cycle3=", Game.active_modifier)
	var a = Game.record_rank("gym", "S", "none")
	var b = Game.record_rank("gym", "A", "no_snacks")
	var c = Game.record_time("gym", 95.5)
	print("REPLAY ranks normal=", Game.best_rank("gym"), " challenge=", Game.best_rank("gym", "no_snacks"), " time=", Game.best_time("gym"), " improved=", a, " ", b, " ", c)
	Game.active_modifier = "none"
	var gal := MedalGallery.new()
	ui_layer.add_child(gal)
	await _wait(0.3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/ui_medal_gallery.png"))
	print("REPLAY gallery=", is_instance_valid(gal))
	gal.queue_free()
	await _wait(0.2)
	# challenge modifier runtime smoke: no_snacks => snacks_left 0
	Game.active_modifier = "no_snacks"
	_enter_campaign(false, "rm101")
	await _wait(0.3)
	start_battle("rm101", true)
	await _wait(2.0)
	print("REPLAY battle_modifier=", battle.modifier, " snacks=", battle.player.snacks_left)
	get_tree().quit()
