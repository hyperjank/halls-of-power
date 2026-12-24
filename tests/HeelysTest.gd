extends "res://scripts/Main.gd"

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _run() -> void:
	Game.new_game()
	_enter_campaign(false, "gym")
	var ck: String = CutsceneScreen.pick_for_territory("gym")
	if ck != "":
		Game.mark_cutscene(ck)
	await _wait(0.25)
	start_battle("gym", false)
	await _wait(0.35)
	var p = battle.player
	p.heelys_on = true
	p.model.set_heelys(true)
	# 1) push-off straight
	Input.action_press("move_forward")
	await _wait(1.0)
	var v1: Vector3 = Vector3(p.velocity.x, 0, p.velocity.z)
	var f1: Vector3 = p.forward()
	print("HEELYS straight speed=", snappedf(v1.length(), 0.01), " align=", snappedf(v1.normalized().dot(f1), 0.01) if v1.length() > 0.1 else 0.0)
	# 2) hard right carve: heading turns, velocity should follow quickly (low lateral slip)
	Input.action_release("move_forward")
	Input.action_press("move_right")
	await _wait(0.45)
	var v2: Vector3 = Vector3(p.velocity.x, 0, p.velocity.z)
	var f2: Vector3 = p.forward()
	var along2: float = v2.dot(f2)
	var lat2: float = (v2 - f2 * along2).length()
	print("HEELYS carve speed=", snappedf(v2.length(), 0.01), " align=", snappedf(v2.normalized().dot(f2), 0.02), " slip=", snappedf(lat2, 0.01))
	# 3) coast: release all, measure slow roll-off and straight tracking
	Input.action_release("move_right")
	var s0: float = v2.length()
	await _wait(0.6)
	var v3: Vector3 = Vector3(p.velocity.x, 0, p.velocity.z)
	var f3: Vector3 = p.forward()
	var lat3: float = (v3 - f3 * v3.dot(f3)).length()
	print("HEELYS coast s0=", snappedf(s0, 0.01), " s0.6=", snappedf(v3.length(), 0.01), " slip=", snappedf(lat3, 0.01))
	# 4) brake/reverse
	Input.action_press("move_back")
	await _wait(0.5)
	var v4: Vector3 = Vector3(p.velocity.x, 0, p.velocity.z)
	print("HEELYS reverse speed=", snappedf(v4.length(), 0.01), " along=", snappedf(v4.dot(p.forward()), 0.01))
	get_tree().quit()
