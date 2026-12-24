class_name Ragdoll
extends Node3D
## Lightweight procedural PS1-style ragdoll: a few colored rigid chunks spawned on death.

static var _active: Array = []
var life: float = 2.8


static func spawn(battle, pos: Vector3, color: Color, impulse: Vector3, big: bool = false) -> void:
	if battle == null or not is_instance_valid(battle):
		return
	var r := Ragdoll.new()
	r.life = 3.4 if big else 2.2
	battle.add_child(r)
	r.global_position = pos
	# keep the screen from filling with debris during 200-unit wars
	_active = _active.filter(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion())
	while _active.size() >= (16 if big else 14) and not _active.is_empty():
		var old = _active.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	_active.append(r)
	var sizes: Array = []
	if big:
		sizes = [Vector3(0.46, 0.62, 0.28), Vector3(0.32, 0.32, 0.32), Vector3(0.2, 0.52, 0.2), Vector3(0.2, 0.52, 0.2), Vector3(0.22, 0.6, 0.22)]
	else:
		sizes = [Vector3(0.42, 0.58, 0.26), Vector3(0.3, 0.3, 0.3)]
	for i in sizes.size():
		var sz: Vector3 = sizes[i]
		var rb := RigidBody3D.new()
		rb.collision_layer = 4
		rb.collision_mask = 1
		rb.mass = 1.0
		rb.linear_damp = 0.4
		rb.angular_damp = 0.8
		var pm := PhysicsMaterial.new()
		pm.bounce = 0.28
		pm.friction = 0.8
		rb.physics_material_override = pm
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var c: Color = color
		if i == 1:
			c = Color(0.9, 0.74, 0.6)  # head/limb contrast
		mat.albedo_color = c.darkened(randf_range(-0.12, 0.12))
		mi.material_override = mat
		rb.add_child(mi)
		rb.position = Vector3(randf_range(-0.25, 0.25), (i * 0.45) if big else (i * 0.42), randf_range(-0.2, 0.2))
		r.add_child(rb)
		var out: Vector3 = Vector3(randf_range(-1, 1), randf_range(0.2, 0.9), randf_range(-1, 1))
		rb.linear_velocity = impulse + out * randf_range(1.5, 3.8)
		rb.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-6, 6), randf_range(-8, 8))


func _process(delta: float) -> void:
	life -= delta
	if life < 0.5:
		var s: float = maxf(0.05, life / 0.5)
		scale = Vector3.ONE * s
	if life <= 0.0:
		_active.erase(self)
		queue_free()
