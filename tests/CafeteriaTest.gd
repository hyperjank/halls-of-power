extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _run() -> void:
	Game.new_game()
	_enter_campaign(false, "cafeteria")
	await _wait(0.4)
	start_battle("cafeteria", true)
	await _wait(6.0)
	var p = battle.player
	print("CAFE_TEST bounds=", battle.arena_bounds, " spawn=", p.global_position, " state=", battle.state, " foes=", battle.enemies_alive(), " kills=", battle.kills)
	if battle.state == "won":
		print("CAFE_RANK ", battle.summary.get("rank", "?") if battle.summary != null else "no-summary")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/cafeteria_new_battle.png"))
	get_tree().quit()
