class_name Actor
extends CharacterBody3D
## Shared combatant base for Player, Enemy and Ally: health, knockback, stun, hit flash,
## collision capsule and a CharacterModel. Teams never physically collide with each other
## (hordes stay fluid); only walls/fixtures block movement.

signal died(actor)

var battle = null
var team: String = "enemy"
var model: CharacterModel
var max_hp: float = 100.0
var hp: float = 100.0
var radius: float = 0.4
var height: float = 1.75
var knock_resist: float = 0.0
var defense_reduction: float = 0.0
var stun_t: float = 0.0
var invuln_t: float = 0.0
var invuln_after: float = 0.0
var kb_vel: Vector3 = Vector3.ZERO
var dead: bool = false
var facing_yaw: float = 0.0
var model_scale: float = 1.0
var body_color: Color = Color.WHITE
var gravity: float = 24.0


func setup_actor(p_team: String, p_model: String, p_scale: float, weapon: String = "", p_radius: float = 0.4) -> void:
	team = p_team
	model_scale = p_scale
	radius = p_radius
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50.0)
	add_to_group("actors")
	if p_team == "enemy":
		add_to_group("enemies")
	elif p_team == "ally":
		add_to_group("allies")
	elif p_team == "player":
		add_to_group("player")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = p_radius
	cap.height = maxf(1.7 * p_scale, p_radius * 2.1 + 0.1)
	cs.shape = cap
	cs.position = Vector3(0, cap.height * 0.5, 0)
	add_child(cs)
	model = CharacterModel.new()
	model.setup(p_model, p_scale, weapon)
	add_child(model)


func set_facing_dir(dir: Vector3, delta: float, rate: float = 12.0) -> void:
	dir.y = 0.0
	if dir.length_squared() < 0.0004:
		return
	var target: float = atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target, clampf(rate * delta, 0.0, 1.0))
	facing_yaw = rotation.y


func face_point(p: Vector3, delta: float, rate: float = 14.0) -> void:
	set_facing_dir(p - global_position, delta, rate)


func forward() -> Vector3:
	var f := -global_transform.basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3(0, 0, -1)


func chest_pos() -> Vector3:
	return global_position + Vector3(0, 1.15 * model_scale, 0)


func head_pos() -> Vector3:
	return global_position + Vector3(0, 1.95 * model_scale, 0)


## Horizontal movement with acceleration and decaying knockback. Subclasses pass desired velocity.
func move_actor(delta: float, desired_vel: Vector3, accel: float = 38.0) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z)
	hv.x = move_toward(hv.x, desired_vel.x, accel * delta)
	hv.z = move_toward(hv.z, desired_vel.z, accel * delta)
	var kb_decay: float = 14.0 + kb_vel.length() * 2.2
	kb_vel = kb_vel.move_toward(Vector3.ZERO, kb_decay * delta)
	velocity.x = hv.x + kb_vel.x
	velocity.z = hv.z + kb_vel.z
	if is_on_floor() and velocity.y <= 0.0:
		velocity.y = -0.5
	elif not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()


func add_knockback(dir: Vector3, force: float) -> void:
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		kb_vel += dir.normalized() * force


func tick_timers(delta: float) -> void:
	if stun_t > 0.0:
		stun_t = maxf(0.0, stun_t - delta)
	if invuln_t > 0.0:
		invuln_t = maxf(0.0, invuln_t - delta)


## Returns actual damage dealt (after defense). opts: crit, stun, guard_break, no_flinch, knock_scale
func take_damage(amount: float, from_pos: Vector3, knock_force: float = 0.0, opts: Dictionary = {}) -> float:
	if dead:
		return 0.0
	if invuln_t > 0.0 and not bool(opts.get("ignore_invuln", false)):
		return 0.0
	var dmg: float = maxf(1.0, amount * (1.0 - defense_reduction))
	if battle != null and not bool(battle.war_mode) and battle.get("skirmish_points") != null:
		var _mom: float = float(battle.get("skirmish_momentum"))
		if team == "enemy" and _mom > 0.45:
			dmg *= 1.15   # player pushing the front: enemies take extra pressure
		elif team == "player" and _mom < -0.60:
			dmg *= 1.12   # enemy pushing us back: they hit harder
	hp -= dmg
	model.flash(0.8, 0.065)
	var dir: Vector3 = global_position - from_pos
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	dir = dir.normalized()
	var kb_mult: float = 1.0 - clampf(knock_resist, 0.0, 0.97)
	var guard_break: float = float(opts.get("guard_break", 0.0))
	if guard_break > 0.0:
		kb_mult = minf(1.0, kb_mult + knock_resist * guard_break)
	add_knockback(dir, knock_force * kb_mult)
	var stun: float = float(opts.get("stun", 0.0)) * (1.0 - clampf(knock_resist, 0.0, 0.95) * 0.85)
	if stun > 0.02:
		stun_t = maxf(stun_t, stun)
	if not bool(opts.get("no_flinch", false)):
		model.flinch()
	on_damaged(dmg, from_pos, opts)
	if hp <= 0.0:
		hp = 0.0
		on_death(from_pos, opts)
	return dmg


func on_damaged(_dmg: float, _from_pos: Vector3, _opts: Dictionary) -> void:
	pass


func on_death(from_pos: Vector3, _opts: Dictionary) -> void:
	if dead:
		return
	dead = true
	velocity = Vector3.ZERO
	kb_vel = Vector3.ZERO
	remove_from_group("enemies")
	remove_from_group("allies")
	remove_from_group("actors")
	collision_layer = 0
	collision_mask = 0
	model.die(global_position - from_pos if from_pos.distance_squared_to(global_position) > 0.01 else Vector3.ZERO)
	died.emit(self)
