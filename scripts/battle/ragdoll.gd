class_name Ragdoll
extends Node3D
## Jointed ragdoll built from the actual character kit meshes (no bricks).
## Six rigid pieces (torso, head, arms, legs) linked by pin joints, with the kit's own
## meshes + material so the kid you knocked out is the kid that tumbles.

static var _active: Array = []
var life: float = 3.6


static func spawn_character(battle, kit_model: String, mat, pos: Vector3, yaw: float, impulse: Vector3, big: bool = false) -> void:
	if battle == null or not is_instance_valid(battle):
		return
	var kit: Dictionary = Assets.get_kit(kit_model)
	if kit.is_empty():
		return
	var r := Ragdoll.new()
	r.life = 4.6 if big else 3.6
	battle.add_child(r)
	r.global_position = pos
	r.rotation.y = yaw
	_active = _active.filter(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion())
	while _active.size() >= (5 if big else 7) and not _active.is_empty():
		var old = _active.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	_active.append(r)
	var use_mat = mat if mat != null else Assets.surface_mat("fabric")
	var kick: Vector3 = impulse * 0.45
	var torso := _piece(r, "Torso", Vector3.ZERO, kit, ["hips", "torso"], [Vector3(0, -0.13, 0), Vector3(0, 0.03, 0)], Vector3(0.46, 0.78, 0.28), Vector3(0, -0.02, 0), use_mat, kick + Vector3(0, 0.8, 0), false)
	var head := _piece(r, "Head", Vector3(0, 0.56, 0), kit, ["head"], [Vector3.ZERO], Vector3(0.34, 0.34, 0.34), Vector3.ZERO, use_mat, kick + Vector3(0, 1.0, 0), true)
	var arm_l := _piece(r, "ArmL", Vector3(-0.31, 0.42, 0), kit, ["upper_arm", "lower_arm", "hand"], [Vector3.ZERO, Vector3(0, -0.275, 0), Vector3(0, -0.537, 0)], Vector3(0.15, 0.82, 0.16), Vector3(0, -0.26, 0), use_mat, kick + Vector3(-0.7, 0.9, 0), false)
	var arm_r := _piece(r, "ArmR", Vector3(0.31, 0.42, 0), kit, ["upper_arm", "lower_arm", "hand"], [Vector3.ZERO, Vector3(0, -0.275, 0), Vector3(0, -0.537, 0)], Vector3(0.15, 0.82, 0.16), Vector3(0, -0.26, 0), use_mat, kick + Vector3(0.7, 0.9, 0), false)
	var leg_l := _piece(r, "LegL", Vector3(-0.11, -0.45, 0), kit, ["upper_leg", "lower_leg", "foot"], [Vector3.ZERO, Vector3(0, -0.42, 0), Vector3(0, -0.82, 0)], Vector3(0.18, 0.96, 0.2), Vector3(0, -0.43, 0), use_mat, kick + Vector3(-0.4, 0.6, 0), false)
	var leg_r := _piece(r, "LegR", Vector3(0.11, -0.45, 0), kit, ["upper_leg", "lower_leg", "foot"], [Vector3.ZERO, Vector3(0, -0.42, 0), Vector3(0, -0.82, 0)], Vector3(0.18, 0.96, 0.2), Vector3(0, -0.43, 0), use_mat, kick + Vector3(0.4, 0.6, 0), false)
	_pin(r, torso, head, Vector3(0, 0.55, 0), "head")
	_pin(r, torso, arm_l, Vector3(-0.30, 0.42, 0), "shoulder", 55.0)
	_pin(r, torso, arm_r, Vector3(0.30, 0.42, 0), "shoulder", 55.0)
	_pin(r, torso, leg_l, Vector3(-0.11, -0.42, 0), "hip", 70.0)
	_pin(r, torso, leg_r, Vector3(0.11, -0.42, 0), "hip", 70.0)


static func _piece(root: Node3D, nm: String, offset: Vector3, kit: Dictionary, parts: Array, mesh_offsets: Array,
		shape_size: Vector3, shape_center: Vector3, mat, impulse: Vector3, sphere: bool) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = nm
	rb.collision_layer = 4
	rb.collision_mask = 1
	rb.mass = 2.2 if nm == "Torso" else (1.1 if sphere else 1.4)
	rb.linear_damp = 0.3
	rb.angular_damp = 0.55
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.15
	pm.friction = 1.0
	rb.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sh: Shape3D = SphereShape3D.new() if sphere else BoxShape3D.new()
	if sphere:
		(sh as SphereShape3D).radius = shape_size.x * 0.5
	else:
		(sh as BoxShape3D).size = shape_size
	cs.shape = sh
	cs.position = shape_center
	rb.add_child(cs)
	for i in range(parts.size()):
		var mesh = kit.get(parts[i], null)
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = mesh_offsets[i]
		rb.add_child(mi)
	rb.position = offset
	root.add_child(rb)
	var out: Vector3 = Vector3(randf_range(-0.8, 0.8), randf_range(0.3, 0.9), randf_range(-0.8, 0.8))
	rb.linear_velocity = impulse * 0.55 + out * 1.3
	rb.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-4, 4), randf_range(-5, 5))
	return rb


static func _pin(root: Node3D, a: RigidBody3D, b: RigidBody3D, at: Vector3, label: String, limit_deg: float = 35.0) -> void:
	var cj := ConeTwistJoint3D.new()
	cj.name = "Joint_" + label + "_" + str(b.name)
	cj.node_a = NodePath("../" + str(a.name))
	cj.node_b = NodePath("../" + str(b.name))
	cj.position = at
	cj.swing_span = deg_to_rad(limit_deg)
	cj.twist_span = deg_to_rad(limit_deg)
	root.add_child(cj)


func _process(delta: float) -> void:
	life -= delta
	if life < 0.7:
		var s: float = maxf(0.03, life / 0.7)
		scale = Vector3.ONE * s
	if life <= 0.0:
		_active.erase(self)
		queue_free()
