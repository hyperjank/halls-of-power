extends "res://scripts/Main.gd"
## Smoke test for platforming movement + furniture colliders.

func _ready() -> void:
	super._ready()
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _tap(act: String) -> void:
	Input.action_press(act)
	await _wait(0.08)
	Input.action_release(act)


func _run() -> void:
	Game.new_game()
	_enter_campaign(false, "rm101")
	await _wait(0.4)
	start_battle("rm101", false)
	await _wait(2.2)
	var p = battle.player
	var y0: float = p.global_position.y
	await _tap("jump")
	await _wait(0.22)
	var y1: float = p.global_position.y
	await _tap("jump")
	await _wait(0.24)
	var y2: float = p.global_position.y
	await _wait(1.4)
	var y3: float = p.global_position.y
	await _tap("heelys")
	var heel: bool = p.heelys_on
	Input.action_press("move_forward")
	await _wait(0.5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/movement_heelys.png"))
	await _wait(0.5)
	var hspeed: float = Vector2(p.velocity.x, p.velocity.z).length()
	Input.action_release("move_forward")
	await _wait(0.6)
	var glide_speed: float = Vector2(p.velocity.x, p.velocity.z).length()
	print("MOVEMENT jump y0=%.2f y1=%.2f y2=%.2f landed=%.2f heelys=%s hspeed=%.2f glide=%.2f" % [y0, y1, y2, y3, str(heel), hspeed, glide_speed])
	# count static collider shapes in the arena
	var i: int = 0
	for n in battle.find_children("*", "StaticBody3D", true, false):
		i += n.get_child_count()
	print("MOVEMENT colliders=", i, " state=", battle.state)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/movement_01.png"))
	get_tree().quit()
