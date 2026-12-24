class_name DodgeballProjectile
extends Node3D
## Enemy ranged projectile: chunky spinning dodgeball that damages the first actor it hits
## or splats against world collision.

var battle
var vel: Vector3 = Vector3.ZERO
var damage: float = 8.0
var life: float = 3.0
var team: String = "enemy"
var hit_radius: float = 0.34
var visual: Node3D
var bounces_left: int = 0


func setup(p_battle, start_pos: Vector3, target_pos: Vector3, speed: float, p_damage: float, p_life: float = 3.0, p_team: String = "enemy", p_bounces: int = 0) -> void:
	battle = p_battle
	bounces_left = p_bounces
	team = p_team
	damage = p_damage
	life = p_life
	position = start_pos
	var dir: Vector3 = target_pos - start_pos
	if dir.length_squared() < 0.01:
		dir = Vector3(0, 0, -1)
	vel = dir.normalized() * speed
	visual = Assets.spawn_weapon("dodgeball")
	visual.scale = Vector3.ONE * 0.62
	add_child(visual)
	add_to_group("projectiles")


func _physics_process(delta: float) -> void:
	if battle == null:
		queue_free()
		return
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var prev: Vector3 = global_position
	var step: Vector3 = vel * delta
	# world collision
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(prev, prev + step, 1)
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			Fx.hit(battle, hit.get("position", prev), Color(1.0, 0.6, 0.42), false)
			Audio.sfx("bounce", 1.0 + randf_range(-0.1, 0.1), -6.0)
			if bounces_left > 0:
				bounces_left -= 1
				var nrm: Vector3 = hit.get("normal", Vector3.UP)
				vel = vel.bounce(nrm) * 0.94
				global_position = Vector3(hit.get("position", prev)) + nrm * 0.14
				life = maxf(life, 1.1)
				return
			queue_free()
			return
	global_position = prev + step
	visual.rotate_y(delta * 15.0)
	visual.rotate_x(delta * 7.0)
	if global_position.y < 0.12:
		Audio.sfx("bounce", 1.0, -8.0)
		queue_free()
		return
	var group := "enemies" if team == "player" else "allies"
	var targets: Array = get_tree().get_nodes_in_group(group).duplicate()
	if team == "enemy":
		var plist: Array = get_tree().get_nodes_in_group("player").duplicate()
		targets.append_array(plist)
	for t in targets:
		if not is_instance_valid(t) or t.dead:
			continue
		if t.get("downed") == true:
			continue
		var center: Vector3 = t.global_position + Vector3(0, 1.05 * float(t.model_scale), 0)
		if center.distance_to(global_position) <= hit_radius + float(t.radius):
			t.take_damage(damage, prev - vel.normalized() * 0.5, 5.0, {"stun": 0.12})
			Fx.hit(battle, global_position, Color(1.0, 0.55, 0.35), false)
			Audio.sfx("bounce", 0.9, -4.0)
			queue_free()
			return
