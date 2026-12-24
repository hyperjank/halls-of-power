extends Node3D
## Regression: doorways in Room 1A must be physically clear (no half-height blockers).

var battle: BattleController

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	Game.new_game()
	battle = BattleController.new()
	battle.name = "Battle"
	add_child(battle)
	battle.start("rm101", false)
	await get_tree().create_timer(0.5, true, false, true).timeout
	var space: PhysicsDirectSpaceState3D = battle.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.7
	var pts := [
		Vector3(-5.3, 0.9, -3.1), Vector3(-5.3, 0.9, -2.0), Vector3(-5.3, 0.9, -0.9),
		Vector3(5.3, 0.9, -3.1), Vector3(5.3, 0.9, -2.0), Vector3(5.3, 0.9, -0.9),
		Vector3(0.0, 0.9, 2.2), Vector3(0.0, 0.9, 3.0), Vector3(0.0, 0.9, 3.8),
	]
	var all_clear := true
	for p in pts:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.transform = Transform3D(Basis(), p)
		q.collision_mask = 1
		var hits: Array = space.intersect_shape(q, 8)
		var blocked: bool = not hits.is_empty()
		if blocked:
			all_clear = false
			print("DOOR BLOCKED at ", p, " hits=", hits.size())
	print("DOORS checked=", pts.size(), " all_clear=", all_clear)
	get_tree().quit()
