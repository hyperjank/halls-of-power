class_name Ragdoll
extends Node3D
## Humanoid PS1-style ragdoll: head, torso, arms, legs and weapon as rigid bodies.
## Deliberately chunky and readable — you should see a kid tumble, not a pile of cubes.

static var _active: Array = []
var life: float = 3.4


static func spawn(battle, pos: Vector3, color: Color, impulse: Vector3, big: bool = false) -> void:
	if battle == null or not is_instance_valid(battle):
		return
	var r := Ragdoll.new()
	r.life = 4.0 if big else 3.0
	battle.add_child(r)
	r.global_position = pos
	_active = _active.filter(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion())
	while _active.size() >= (10 if big else 12) and not _active.is_empty():
		var old = _active.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	_active.append(r)
	var skin := Color(0.9, 0.74, 0.6)
	var pants := Color(0.24, 0.27, 0.36)
	var shirt: Color = color
	var wood := Color(0.82, 0.66, 0.36)
	var kick: Vector3 = impulse * 0.5
	# [kind, local position, size color, mesh kind]
	var parts: Array = [
		["head", Vector3(0.0, 0.66, 0.0), skin],
		["torso", Vector3(0.0, 0.06, 0.0), shirt],
		["leg_l", Vector3(-0.115, -0.44, 0.0), pants],
		["leg_r", Vector3(0.115, -0.44, 0.0), pants],
	]
	if big:
		parts.append(["arm_l", Vector3(-0.34, 0.10, 0.0), shirt.darkened(0.12)])
		parts.append(["arm_r", Vector3(0.34, 0.10, 0.0), shirt.darkened(0.12)])
		parts.append(["weapon", Vector3(0.36, 0.18, 0.12), wood])
	else:
		parts.append(["arm_l", Vector3(-0.33, 0.10, 0.0), shirt.darkened(0.12)])
	for part in parts:
		var kind: String = part[0]
		var rb := RigidBody3D.new()
		rb.collision_layer = 4
		rb.collision_mask = 1
		rb.mass = 0.8
		rb.linear_damp = 0.35
		rb.angular_damp = 0.6
		var pm := PhysicsMaterial.new()
		pm.bounce = 0.22
		pm.friction = 0.95
		rb.physics_material_override = pm
		var cs := CollisionShape3D.new()
		var mi := MeshInstance3D.new()
		var col: Color = part[2]
		var dim := Vector3.ONE
		if kind == "head":
			var sm := SphereMesh.new()
			sm.radius = 0.165
			sm.height = 0.33
			sm.radial_segments = 8
			sm.rings = 4
			mi.mesh = sm
			var ss := SphereShape3D.new()
			ss.radius = 0.165
			cs.shape = ss
			col = skin
		else:
			var bm := BoxMesh.new()
			var bs := BoxShape3D.new()
			match kind:
				"torso":
					dim = Vector3(0.42, 0.60, 0.25)
				"arm_l", "arm_r":
					dim = Vector3(0.145, 0.50, 0.155)
				"leg_l", "leg_r":
					dim = Vector3(0.175, 0.70, 0.185)
				"weapon":
					dim = Vector3(0.065, 0.13, 0.72)
					col = wood
			bm.size = dim
			mi.mesh = bm
			bs.size = dim
			cs.shape = bs
		rb.add_child(cs)
		mi.material_override = StandardMaterial3D.new()
		var mat: StandardMaterial3D = mi.material_override
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = col
		rb.add_child(mi)
		rb.position = part[1]
		r.add_child(rb)
		var out: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(0.35, 1.1), randf_range(-1.0, 1.0)).normalized()
		rb.linear_velocity = kick + out * randf_range(1.2, 2.8) + Vector3(0, randf_range(0.8, 2.0), 0)
		rb.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-5, 5), randf_range(-7, 7))


func _process(delta: float) -> void:
	life -= delta
	if life < 0.6:
		var s: float = maxf(0.05, life / 0.6)
		scale = Vector3.ONE * s
	if life <= 0.0:
		_active.erase(self)
		queue_free()
