class_name Ragdoll
extends Node3D
## Jointed ragdoll built from the ACTUAL character kit meshes (same meshes/material as the living
## kid) and exact CharacterModel pivot offsets, linked with ConeTwist joints. No mannequin parts.

static var _active: Array = []
var life: float = 3.6


static func spawn_character(battle, kit_model: String, mat, pos: Vector3, yaw: float, impulse: Vector3, big: bool = false, scale: float = 1.0) -> void:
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
	var base_mat = mat if mat is ShaderMaterial else Assets.surface_mat("fabric")
	var use_mat = base_mat.duplicate()
	if use_mat is ShaderMaterial:
		(use_mat as ShaderMaterial).set_shader_parameter("flash", 0.0)
	var s: float = maxf(0.5, scale)
	var kick: Vector3 = impulse * 0.45
	var torso_y: float = 1.01 * s
	var torso := _piece(r, "Torso", Vector3(0, torso_y, 0), kit, ["hips", "torso"], [Vector3(0, -0.06 * s, 0), Vector3.ZERO],
		Vector3(0.46, 0.72, 0.28) * s, Vector3(0, 0, 0), use_mat, s, kick + Vector3(0, 0.8, 0), false)
	var head := _piece(r, "Head", Vector3(0, 1.56 * s, 0), kit, ["head"], [Vector3.ZERO],
		Vector3(0.34, 0.34, 0.34) * s, Vector3.ZERO, use_mat, s, kick + Vector3(0, 1.0, 0), true)
	var arm_l := _piece(r, "ArmL", Vector3(-0.232 * s, 1.465 * s, 0), kit, ["upper_arm", "lower_arm", "hand"],
		[Vector3.ZERO, Vector3(0, -0.275 * s, 0), Vector3(0, -0.537 * s, 0)], Vector3(0.15, 0.82, 0.16) * s, Vector3(0, -0.26 * s, 0), use_mat, s, kick + Vector3(-0.7, 0.9, 0), false)
	var arm_r := _piece(r, "ArmR", Vector3(0.232 * s, 1.465 * s, 0), kit, ["upper_arm", "lower_arm", "hand"],
		[Vector3.ZERO, Vector3(0, -0.275 * s, 0), Vector3(0, -0.537 * s, 0)], Vector3(0.15, 0.82, 0.16) * s, Vector3(0, -0.26 * s, 0), use_mat, s, kick + Vector3(0.7, 0.9, 0), false)
	var leg_l := _piece(r, "LegL", Vector3(-0.105 * s, 0.89 * s, 0), kit, ["upper_leg", "lower_leg", "foot"],
		[Vector3.ZERO, Vector3(0, -0.42 * s, 0), Vector3(0, -0.82 * s, 0)], Vector3(0.18, 0.96, 0.2) * s, Vector3(0, -0.43 * s, 0), use_mat, s, kick + Vector3(-0.4, 0.6, 0), false)
	var leg_r := _piece(r, "LegR", Vector3(0.105 * s, 0.89 * s, 0), kit, ["upper_leg", "lower_leg", "foot"],
		[Vector3.ZERO, Vector3(0, -0.42 * s, 0), Vector3(0, -0.82 * s, 0)], Vector3(0.18, 0.96, 0.2) * s, Vector3(0, -0.43 * s, 0), use_mat, s, kick + Vector3(0.4, 0.6, 0), false)
	_pin(r, torso, head, Vector3(0, 1.56 * s, 0), "neck")
	_pin(r, torso, arm_l, Vector3(-0.232 * s, 1.465 * s, 0), "shoulder", 60.0)
	_pin(r, torso, arm_r, Vector3(0.232 * s, 1.465 * s, 0), "shoulder", 60.0)
	_pin(r, torso, leg_l, Vector3(-0.105 * s, 0.89 * s, 0), "hip", 75.0)
	_pin(r, torso, leg_r, Vector3(0.105 * s, 0.89 * s, 0), "hip", 75.0)


static func _piece(root: Node3D, nm: String, offset: Vector3, kit: Dictionary, parts: Array, mesh_offsets: Array,
		shape_size: Vector3, shape_center: Vector3, mat, s: float, impulse: Vector3, sphere: bool) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = nm
	rb.collision_layer = 4
	rb.collision_mask = 1
	rb.mass = 2.4 if nm == "Torso" else (1.0 if sphere else 1.3)
	rb.linear_damp = 0.35
	rb.angular_damp = 0.65
	rb.gravity_scale = 1.15
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.12
	pm.friction = 1.0
	rb.physics_material_override = pm
	var cs := CollisionShape3D.new()
	if sphere:
		var ss := SphereShape3D.new()
		ss.radius = shape_size.x * 0.5
		cs.shape = ss
	else:
		var bs := BoxShape3D.new()
		bs.size = shape_size
		cs.shape = bs
	cs.position = shape_center
	rb.add_child(cs)
	for i in range(parts.size()):
		var mesh = kit.get(parts[i], null)
		if mesh == null or not (mesh is Mesh):
			continue
		var mi: MeshInstance3D = Assets.make_mesh_instance(mesh, mat)
		mi.position = mesh_offsets[i]
		mi.scale = Vector3.ONE * s
		rb.add_child(mi)
	rb.position = offset
	root.add_child(rb)
	var out: Vector3 = Vector3(randf_range(-0.7, 0.7), randf_range(0.25, 0.8), randf_range(-0.7, 0.7))
	rb.linear_velocity = impulse * 0.55 + out * 1.2
	rb.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-4, 4), randf_range(-5, 5))
	return rb


static func _pin(root: Node3D, a: RigidBody3D, b: RigidBody3D, at: Vector3, label: String, limit_deg: float = 45.0) -> void:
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
		var k: float = maxf(0.05, life / 0.7)
		scale = Vector3.ONE * k
	if life <= 0.0:
		_active.erase(self)
		queue_free()
