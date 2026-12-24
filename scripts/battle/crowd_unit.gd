class_name CrowdUnit
extends CharacterBody3D
## Single-mesh low-cost soldier for the whole-school war mode.
## ~1 draw call, no rig, cheap AI — this is what lets 200+ units fight at once.

var battle = null
var team: String = "enemy"
var model_key: String = "hall_monitor"
var color: Color = Color(0.6, 0.65, 0.75)
var hp: float = 30.0
var max_hp: float = 30.0
var damage: float = 5.0
var speed: float = 3.4
var radius: float = 0.42
var dead: bool = false
var downed: bool = false
var is_leader: bool = false
var role: String = "melee"
var state: String = "approach"
var guard_broken_t: float = 0.0
var model_scale: float = 0.95
var stats: Dictionary = {"name": "", "offenses": [], "hp": 30.0}
var mesh: Node3D = null
var target = null
var _retarget_t: float = 0.0
var _attack_cd: float = 0.0
var _retarget_cd: float = randf_range(0.15, 0.65)
var _lunge: float = 0.0
var _flash: float = 0.0
var _bob: float = randf() * TAU
var _stuck_t: float = 0.0
var _hunter: bool = false


func setup(p_battle, p_team: String, p_model: String, pos: Vector3, p_level: int) -> void:
	battle = p_battle
	team = p_team
	model_key = p_model
	global_position = pos
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.3
	var base_hp: float = 30.0 if team == "enemy" else 40.0
	hp = base_hp * (1.0 + 0.14 * float(p_level - 1))
	max_hp = hp
	stats["hp"] = max_hp
	damage = (1.3 + 0.22 * float(p_level)) if team == "enemy" else (3.8 + 0.32 * float(p_level))
	speed = randf_range(3.0, 4.0)
	model_scale = randf_range(0.88, 1.04)
	var path: String = "res://assets/models/chars/crowd_%s.glb" % model_key
	var scene: PackedScene = load(path) if ResourceLoader.exists(path) else null
	if scene != null:
		mesh = scene.instantiate()
		add_child(mesh)
		mesh.scale = Vector3.ONE * model_scale
		if Assets.has_method("surface_mat"):
			var smat = Assets.surface_mat("fabric")
			for mi in mesh.find_children("*", "MeshInstance3D", true, false):
				mi.material_override = smat
		# slight per-kid color variation via vertex-tint would need material copies; keep single shared material
	else:
		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.3
		cap.height = 1.6
		body.mesh = cap
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		body.material_override = m
		add_child(body)
		mesh = body
	# determine accent color for ragdoll
	if team == "ally":
		color = Color(0.45, 0.68, 0.95)
	else:
		color = Color(0.78, 0.4, 0.34) if model_key in ["bully", "dodgeballer"] else Color(0.42, 0.5, 0.68)
	if model_key == "prefect":
		color = Color(0.28, 0.36, 0.62)
	_hunter = (team == "enemy" and randf() < 0.16)
	if team == "ally":
		add_to_group("allies")
	else:
		add_to_group("enemies")


func _physics_process(delta: float) -> void:
	if dead:
		return
	_bob += delta * 9.0
	_lunge = maxf(0.0, _lunge - delta * 4.0)
	_flash = maxf(0.0, _flash - delta)
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_retarget_cd -= delta
	if mesh != null and is_instance_valid(mesh):
		mesh.position.y = absf(sin(_bob)) * 0.035
		mesh.rotation.x = -_lunge * 1.3
	# cheap retargeting
	if _retarget_cd <= 0.0:
		_retarget_cd = randf_range(0.45, 0.95)
		target = _pick_target()
	# move / attack
	var dest: Vector3 = global_position
	if is_instance_valid(target):
		if "dead" in target and target.dead:
			target = null
	if is_instance_valid(target):
		dest = target.global_position
		var d: float = Vector2(dest.x - global_position.x, dest.z - global_position.z).length()
		if d <= 1.85:
			_face(dest)
			velocity.x = 0.0
			velocity.z = 0.0
			if _attack_cd <= 0.0:
				_attack(d, target)
		else:
			_move_toward(dest, delta)
	else:
		var mp: Vector3 = battle.war_march_point(team, global_position) if battle != null and battle.has_method("war_march_point") else global_position
		if global_position.distance_to(mp) > 2.0:
			_move_toward(mp, delta)
		else:
			velocity.x = 0.0
			velocity.z = 0.0
	velocity.y -= 22.0 * delta
	move_and_slide()
	if global_position.y < -4.0:
		global_position = Vector3(global_position.x, 0.1, global_position.z)
		velocity = Vector3.ZERO


func _move_toward(dest: Vector3, _delta: float) -> void:
	var dir: Vector3 = Vector3(dest.x - global_position.x, 0.0, dest.z - global_position.z)
	if dir.length() < 0.05:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	dir = dir.normalized()
	# tiny deterministic sidestep so crowds don't collapse into one line
	var side: float = sin(float(get_instance_id() % 97) * 0.7 + Time.get_ticks_msec() * 0.0006) * 0.35
	var dir2: Vector3 = (dir + dir.cross(Vector3.UP) * side).normalized()
	velocity.x = dir2.x * speed
	velocity.z = dir2.z * speed
	_face(dest)


func _face(p: Vector3) -> void:
	var dir: Vector3 = Vector3(p.x - global_position.x, 0.0, p.z - global_position.z)
	if dir.length_squared() > 0.01:
		rotation.y = atan2(-dir.x, -dir.z)


func _pick_target():
	if battle == null:
		return null
	var tree := get_tree()
	var groups: Array = ["allies"] if team == "enemy" else ["enemies"]
	var best = null
	var best_d: float = 18.0
	for g in groups:
		for n in tree.get_nodes_in_group(g):
			if n == self or not is_instance_valid(n):
				continue
			if n.get("dead") == true or n.get("downed") == true:
				continue
			var d: float = global_position.distance_squared_to(n.global_position)
			if d < best_d * best_d:
				best_d = sqrt(d)
				best = n
	# only a fraction of the horde (plus anyone the player bumps into) chases the player directly;
	# the rest fight the allied crowd and march on bases — that is what makes the line push and pull.
	if team == "enemy" and battle.player != null and is_instance_valid(battle.player) and not battle.player.dead:
		var pd: float = global_position.distance_to(battle.player.global_position)
		if pd < 2.6 or (_hunter and pd < 10.0):
			if pd < best_d or _hunter:
				best = battle.player
	return best


func _attack(d: float, _t) -> void:
	_attack_cd = randf_range(1.3, 2.1) if team == "enemy" else randf_range(0.8, 1.3)
	_lunge = 1.0
	if d > 2.4:
		return
	if target != null and is_instance_valid(target) and target.has_method("take_damage"):
		var dealt = target.take_damage(damage, global_position, 1.2, {"stun": 0.05})
		if dealt > 0.0 and target.is_in_group("player"):
			pass


func take_damage(raw: float, from_pos: Vector3, knock: float = 0.0, _opts: Dictionary = {}) -> float:
	if dead:
		return 0.0
	hp -= raw
	_flash = 0.1
	if knock > 0.0 or from_pos != Vector3.ZERO:
		var dir: Vector3 = (global_position - from_pos)
		dir.y = 0.0
		if dir.length() > 0.01:
			velocity += dir.normalized() * minf(knock * 1.2, 3.0)
	if hp <= 0.0:
		die(from_pos)
	return raw


func apply_status(_kind: String, _dur: float, _amt: float = 0.0) -> void:
	pass


func chest_pos() -> Vector3:
	return global_position + Vector3(0, 1.05 * model_scale, 0)


func head_pos() -> Vector3:
	return global_position + Vector3(0, 1.62 * model_scale, 0)


func die(from_pos: Vector3) -> void:
	if dead:
		return
	dead = true
	remove_from_group("enemies")
	remove_from_group("allies")
	collision_layer = 0
	collision_mask = 0
	var away: Vector3 = global_position - from_pos
	away.y = 0.0
	if away.length() > 0.01:
		away = away.normalized()
	Ragdoll.spawn_character(battle, model_key, Assets.surface_mat("fabric"), global_position + Vector3(0, 0.95, 0), rotation.y, away * 1.8 + Vector3(0, 1.0, 0), false)
	if battle != null and battle.has_method("war_crowd_death"):
		battle.war_crowd_death(self)
	queue_free()
