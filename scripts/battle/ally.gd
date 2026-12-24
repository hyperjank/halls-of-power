class_name Ally
extends Actor
## Recruited schoolmate. Follows the player, engages nearby enemies and gets back up after
## a short breather when knocked down (so the roster stays useful across a long battle).

const WEAPONS := ["ruler", "meterstick", "spork", "broom"]
const DOWN_TIME := 9.0

var index: int = 0
var ally_name: String = "Sidekick"
var crew_id: String = ""
var damage: float = 11.0
var speed: float = 4.2
var target = null
var target_timer: float = 0.0
var think_timer: float = 0.0
var state: String = "approach"
var state_t: float = 0.0
var state_dur: float = 0.0
var cooldown_t: float = 0.0
var slot_angle: float = 0.0
var downed: bool = false
var down_timer: float = 0.0
var follow_point: Vector3 = Vector3.ZERO
var sep_vec: Vector3 = Vector3.ZERO


func setup_ally(p_battle, p_index: int, pos: Vector3, p_crew: Dictionary = {}) -> void:
	battle = p_battle
	index = p_index
	var ad: Dictionary = GameData.allies
	var names: Array = ad.get("names", ["Sidekick"])
	ally_name = str(names[randi() % names.size()] if p_crew.is_empty() else names[p_index % names.size()])
	var lvl: int = Game.level()
	max_hp = float(ad.get("hp", 90)) + 12.0 * float(lvl - 1)
	damage = float(ad.get("damage", 11)) + 2.3 * float(lvl - 1)
	if not p_crew.is_empty():
		ally_name = str(p_crew.get("name", ally_name))
		crew_id = str(p_crew.get("id", ""))
		var cb: Dictionary = Game.companion_combat_bonus(str(p_crew.get("id", "")))
		max_hp = round(max_hp * float(cb.get("hp_mult", 1.0)))
		damage *= float(cb.get("damage_mult", 1.0))
	else:
		# literal extras
		match ally_name:
			"Quiet Samantha":
				damage *= 1.35
				max_hp *= 0.9
			"Timmy Two-Lunches":
				max_hp *= 1.35
			"Riley Recorder":
				damage *= 1.1
			"Backpack Doug":
				max_hp *= 1.18
			"Hallway Gus":
				pass
			"Late-Pass Leo":
				damage *= 1.25
				max_hp *= 0.85
	hp = max_hp
	speed = float(ad.get("speed", 4.2))
	var wkey: String = str(WEAPONS[p_index % WEAPONS.size()])
	var scl: float = 0.95 + 0.02 * float(p_index % 3)
	var model_key: String = "ally"
	if not p_crew.is_empty():
		model_key = str(p_crew.get("model", "ally"))
	setup_actor("ally", model_key, scl, wkey, 0.4)
	knock_resist = 0.25
	invuln_after = 0.25
	slot_angle = PI + (float(p_index) - 1.0) * 0.72
	position = Vector3(pos.x, 0.02, pos.z)
	cooldown_t = randf_range(0.2, 0.8)
	think_timer = randf() * 0.12


func _physics_process(delta: float) -> void:
	if dead or battle == null:
		return
	tick_timers(delta)
	if downed:
		down_timer -= delta
		if down_timer <= 0.0:
			_revive()
		return
	cooldown_t = maxf(0.0, cooldown_t - delta)
	target_timer -= delta
	if target == null or not is_instance_valid(target) or target.dead:
		target_timer = 0.0
	if target_timer <= 0.0:
		target_timer = 0.45
		_pick_target()
	think_timer -= delta
	if think_timer <= 0.0:
		think_timer = 0.16
		_update_sep()

	var desired := Vector3.ZERO
	match state:
		"windup":
			state_t += delta
			if target != null and is_instance_valid(target) and not target.dead:
				face_point(target.global_position, delta, 10.0)
			if state_t >= state_dur:
				_resolve_hit()
		"recover":
			state_t += delta
			if state_t >= state_dur:
				state = "approach"
				state_t = 0.0
		"approach":
			desired = _approach(delta)
	if stun_t > 0.0:
		desired = Vector3.ZERO
	desired += sep_vec
	move_actor(delta, desired)
	var spd: float = Vector2(velocity.x, velocity.z).length()
	model.set_locomotion(clampf(spd / 5.4, 0.0, 1.15))


func _has_los(t: Node3D) -> bool:
	# walls only: chest-to-chest ray, same rule the player and enemies use
	var space := get_world_3d().direct_space_state
	if space == null or t == null or not is_instance_valid(t):
		return true
	var q := PhysicsRayQueryParameters3D.create(chest_pos(), t.chest_pos(), 1)
	return space.intersect_ray(q).is_empty()


func _pick_target() -> void:
	var best = null
	var best_score: float = INF
	var ppos: Vector3 = battle.player.global_position if is_instance_valid(battle.player) else global_position
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		if not _has_los(e):
			continue  # no shouting matches through walls; follow the player instead
		var d_self: float = global_position.distance_to(e.global_position)
		var d_player: float = ppos.distance_to(e.global_position)
		if d_player > 16.0 and d_self > 9.0:
			continue
		var sc: float = d_self + d_player * 0.35
		if bool(e.get("is_leader")):
			sc -= 1.2
		if sc < best_score:
			best_score = sc
			best = e
	target = best


func _update_sep() -> void:
	sep_vec = Vector3.ZERO
	for o in get_tree().get_nodes_in_group("allies"):
		if o == self or not is_instance_valid(o) or o.dead or o.get("downed") == true:
			continue
		var d: Vector3 = global_position - o.global_position
		d.y = 0.0
		if d.length() > 0.01 and d.length() < 0.95:
			sep_vec += d.normalized() * (0.95 - d.length()) * 2.0


func _approach(delta: float) -> Vector3:
	if target != null and is_instance_valid(target) and not target.dead and not _has_los(target):
		target = null
	if target != null and is_instance_valid(target) and not target.dead:
		var to_t: Vector3 = target.global_position - global_position
		to_t.y = 0.0
		var d: float = to_t.length()
		var dir: Vector3 = to_t.normalized() if d > 0.01 else forward()
		var reach: float = 1.75
		var ppos: Vector3 = battle.player.global_position
		var target_near_player: bool = target.global_position.distance_to(ppos) < 14.0 or d < 6.0
		if target_near_player:
			face_point(target.global_position, delta, 10.0)
			if d <= reach + float(target.radius) * 0.5 + 0.25:
				if cooldown_t <= 0.0 and stun_t <= 0.0:
					_start_attack()
				return dir * 0.15
			return dir * speed
	# follow the player in a loose formation offset behind them
	var p: Node3D = battle.player
	var a: float = PI + (float(index) - 1.0) * 0.7 + sin(battle.battle_time * 0.35 + index) * 0.16
	follow_point = p.global_position + Vector3(sin(a) * 2.1, 0, cos(a) * 2.1).rotated(Vector3.UP, p.rotation.y)
	var to_f: Vector3 = follow_point - global_position
	to_f.y = 0.0
	var df: float = to_f.length()
	if df > 0.65:
		set_facing_dir(to_f, delta, 10.0)
		return to_f.normalized() * speed * (1.0 if df > 2.5 else 0.85)
	return Vector3.ZERO


func _start_attack() -> void:
	state = "windup"
	state_t = 0.0
	state_dur = 0.28
	cooldown_t = 1.0
	model.cancel_attack()
	model.play_attack(1 if index % 2 == 0 else 0, 0.28 + 0.42)


func _resolve_hit() -> void:
	state = "recover"
	state_t = 0.0
	state_dur = 0.38
	if target == null or not is_instance_valid(target) or target.dead:
		return
	var to: Vector3 = target.global_position - global_position
	to.y = 0.0
	if to.length() <= 2.25 + float(target.radius) * 0.5 and _has_los(target):
		var raw: float = damage * randf_range(0.9, 1.1)
		var dealt: float = float(target.take_damage(raw, global_position, 3.5, {"stun": 0.12}))
		if dealt > 0.0:
			battle.damage_dealt += dealt
			Fx.hit(battle, target.chest_pos(), Color(0.55, 0.95, 1.0), false)
			Fx.damage_number(battle, target.head_pos() + Vector3(0, 0.1, 0), int(round(dealt)), Color(0.62, 0.95, 1.0))
			Audio.sfx("hit_light", randf_range(0.95, 1.1), -10.0)
			battle.register_combo_hit()


func on_death(from_pos: Vector3, opts: Dictionary) -> void:
	if downed:
		return
	# Allies don't die: they take a knee and recover after a short breather.
	downed = true
	down_timer = DOWN_TIME
	hp = 0.0
	velocity = Vector3.ZERO
	kb_vel = Vector3.ZERO
	remove_from_group("allies")
	collision_layer = 0
	collision_mask = 0
	model.die(global_position - from_pos)
	battle.on_ally_down(self)


func _revive() -> void:
	downed = false
	hp = max_hp * 0.5
	collision_layer = 2
	collision_mask = 1
	add_to_group("allies")
	model.revive()
	invuln_t = 0.8
	Fx.heal(battle, global_position)
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.3, 0), "BACK IN!", Color(0.6, 1.0, 0.65), 0.0040, 0.9, 0.3)
	Audio.sfx("heal", 1.15, -8.0)
	state = "approach"
	state_t = 0.0
