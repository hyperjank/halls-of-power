extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _run() -> void:
	Game.new_game()
	_enter_campaign(false, "gym")
	await _wait(0.4)
	start_battle("gym", true)
	await _wait(5.0)
	var p = battle.player
	print("GYM_TEST bounds=", battle.arena_bounds, " spawn=", p.global_position, " state=", battle.state, " foes=", battle.enemies_alive())
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/gym_new_battle.png"))
	await _wait(2.0)
	print("GYM_TEST2 state=", battle.state, " kills=", battle.kills, " hp=", p.hp, " pos=", p.global_position)
	get_tree().quit()
