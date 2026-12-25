class_name Enemy
extends Actor
## Data-driven enemy AI. Archetypes: melee, bruiser, ranged and elite. Named leaders add
## telegraphed abilities (ground slam, charge lane, dodgeball volley) and a half-health
## summon. All numbers come from data/enemies.json scaled by GameData.scaled_enemy().

const LEADER_WEAPONS := {
	"deputy_kevin": "meterstick", "officer_marge": "broom", "captain_chad": "dodgeball",
	"lunch_lady_hilda": "plunger", "coach_brenda": "broom", "paint_pete": "encyclopedia",
	"the_bookworm": "encyclopedia", "admin_admin": "ruler", "doctor_detention": "extinguisher",
	"dean_discipline": "ruler", "vice_principal_vex": "extinguisher", "principal_powers": "hallpass"
}
const ARCH_WEAPONS := {"hall_monitor": "ruler", "bully": "dodgeball", "dodgeballer": "", "prefect": "ruler"}
const SLAM_RADIUS := 3.8
const CHARGE_DIST := 9.8
const CHARGE_SPEED_MULT := 4.8

var stats: Dictionary = {}
var arch: String = "hall_monitor"
var is_leader: bool = false
var leader_id: String = ""
var role: String = "melee"
var arch_id: String = ""
var admin_shield_t: float = 0.0
var ward_t: float = 0.0
var ability_casts: Dictionary = {}
var _grapple_hits: int = 0
var _grapple_cd: float = 0.0
var _lost_t: float = 0.0
var _stuck_t: float = 0.0
var _stuck_pos: Vector3 = Vector3.ZERO
var _no_los_t: float = 0.0
var _prog_t: float = 0.0
var _last_tdist: float = 999.0
var target = null
var target_timer: float = 0.0
var think_timer: float = 0.0
var state: String = "approach"
var state_t: float = 0.0
var state_dur: float = 0.0
var cooldown_t: float = 0.0
var slot_angle: float = 0.0
var slot_radius: float = 1.75
var sep_vec: Vector3 = Vector3.ZERO
var strafe_dir: float = 1.0
var strafe_t: float = 0.0

var speed: float = 3.0
var attack_range: float = 2.0
var attack_arc: float = 80.0
var windup: float = 0.45
var recover: float = 0.55
var cooldown: float = 1.1
var projectile_speed: float = 15.0
var keep_distance: float = 7.5
var double_strike: bool = false
var double_pending: bool = false
var attack_scale: float = 1.0

# leader abilities
var abilities: Array = []
var ability_cd_t: float = 5.0
var ability_cd: float = 6.0
var ability_index: int = 0
var active_ability: String = ""
var ability_target_pos: Vector3 = Vector3.ZERO
var charge_dir: Vector3 = Vector3.ZERO
var charge_start: Vector3 = Vector3.ZERO
var charge_prev: Vector3 = Vector3.ZERO
var charge_hit: Dictionary = {}
var volley_arch: String = "dodgeballer"
var summon_threshold: float = -1.0
var summoned: bool = false
var enraged: bool = false
var guard_broken_t: float = 0.0
var guard_chip: float = 0.0
var bleed_t: float = 0.0
var bleed_dps: float = 0.0
var bleed_tick: float = 0.0
var slow_t: float = 0.0
var slow_amt: float = 0.0
var vuln_t: float = 0.0
var vuln_amt: float = 0.0
var offense_cd: float = 0.0
var _support_t: float = 2.5
var telegraph_node: Node3D = null
var telegraph_extra: Dictionary = {}
var dust_t: float = 0.0


func setup_enemy(p_battle, scaled: Dictionary, pos: Vector3, p_slot_angle: float) -> void:
	battle = p_battle
	stats = scaled
	arch = str(scaled.get("arch", "hall_monitor"))
	is_leader = bool(scaled.get("is_leader", false))
	leader_id = str(scaled.get("leader_id", ""))
	role = str(scaled.get("role", "melee" if not is_leader else "leader"))
	slot_angle = p_slot_angle
	var model_name: String = str(scaled.get("model", "hall_monitor"))
	arch_id = str(scaled.get("arch", ""))
	var scale_f: float = float(scaled.get("scale", 1.0))
	var wkey: String = ""
	if is_leader:
		wkey = str(LEADER_WEAPONS.get(leader_id, "meterstick"))
	else:
		wkey = str(ARCH_WEAPONS.get(arch, "ruler"))
	setup_actor("enemy", model_name, scale_f, wkey, float(scaled.get("radius", 0.42)))
	max_hp = float(scaled.get("hp", 40))
	hp = max_hp
	knock_resist = float(scaled.get("knock_resist", 0.0))
	speed = float(scaled.get("speed", 3.0))
	attack_range = float(scaled.get("attack_range", 2.0))
	attack_arc = float(scaled.get("attack_arc", 80.0))
	windup = float(scaled.get("windup", 0.45))
	recover = float(scaled.get("recover", 0.55))
	cooldown = float(scaled.get("cooldown", 1.1))
	projectile_speed = float(scaled.get("projectile_speed", 15.0))
	keep_distance = float(scaled.get("keep_distance", 7.5))
	double_strike = bool(scaled.get("double_strike", false))
	slot_radius = minf(attack_range * 0.74, 2.1)
	position = Vector3(pos.x, 0.02, pos.z)
	slot_angle = p_slot_angle
	cooldown_t = randf_range(0.5, 1.6)
	think_timer = randf_range(0.0, 0.18)
	target_timer = 0.0
	strafe_dir = 1.0 if randf() < 0.5 else -1.0
	strafe_t = randf_range(0.8, 2.2)
	if is_leader:
		abilities = stats.get("abilities", [])
		ability_cd = float(stats.get("ability_cd", 6.0))
		ability_cd_t = ability_cd * randf_range(0.65, 0.9)
		volley_arch = str(scaled.get("volley_arch", "dodgeballer"))
		var sm = scaled.get("summon", null)
		summon_threshold = float(sm) if sm != null else -1.0
		add_to_group("leaders")


func _physics_process(delta: float) -> void:
	admin_shield_t = maxf(0.0, admin_shield_t - delta)
	ward_t = maxf(0.0, ward_t - delta)
	_grapple_cd = maxf(0.0, _grapple_cd - delta)
	if dead or battle == null:
		return
	var _auto_reloc: bool = bool(battle.autoplay)
	tick_timers(delta)
	# Close but no line of sight (wedged behind a counter/desk): relocate to an open slot
	# around the target instead of banging on the furniture while autoplay can't hit us.
	if _auto_reloc and state == "approach" and target != null and is_instance_valid(target) and not target.dead and battle != null:
		var nld: float = global_position.distance_to(target.global_position)
		if nld <= float(attack_range) + 2.6 and not _has_line_of_sight(target):
			_no_los_t += delta
			if _no_los_t > 2.2:
				_no_los_t = 0.0
				_relocate_near_target(target, 1.9)
		else:
			_no_los_t = 0.0
	# Distance-progress leash: if an approaching enemy hasn't closed distance for 3 s,
	# it is navigating against furniture/corners; hop it to a clear slot near its target.
	if _auto_reloc and state == "approach" and target != null and is_instance_valid(target) and not target.dead and battle != null:
		_prog_t += delta
		if _prog_t >= 3.0:
			_prog_t = 0.0
			var td: float = global_position.distance_to(target.global_position)
			if td > 4.5 and td > _last_tdist - 0.6:
				_relocate_near_target(target, 2.7)
			_last_tdist = minf(td, _last_tdist)
			if td < 4.5:
				_last_tdist = 999.0
	# Stuck leash: an approaching enemy that hasn't made progress for 2.5 s (wedged on a
	# corner/counter or behind a wall) repositions near its target instead of stalling.
	_stuck_t += delta
	if _stuck_t >= 2.5:
		_stuck_t = 0.0
		if _auto_reloc and state == "approach" and target != null and is_instance_valid(target) and not target.dead and battle != null:
			var sdist: float = global_position.distance_to(target.global_position)
			if sdist > 2.6 and global_position.distance_to(_stuck_pos) < 0.45:
				var sdir: Vector3 = global_position - target.global_position
				sdir.y = 0.0
				if sdir.length() < 0.2:
					sdir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
				_relocate_near_target(target, 2.6)
		_stuck_pos = global_position
	# Lost/out-of-LOS leash: ranged enemies that end up behind geometry relocate near
	# their target instead of turning a fight into hide-and-seek (also unblocks autoplay).
	if _auto_reloc and not is_leader and target != null and is_instance_valid(target) and not target.dead and battle != null:
		var ldist: float = global_position.distance_to(target.global_position)
		if ldist > 6.5 and not _has_line_of_sight(target):
			_lost_t += delta
			if _lost_t > (5.0 if role == "ranged" else 7.5):
				_lost_t = 0.0
				var off := Vector3(randf_range(-5.0, 5.0), 0.02, randf_range(-5.0, 5.0))
				var np: Vector3 = battle._clamp_inside_arena(target.global_position + off)
				global_position = Vector3(np.x, 0.02, np.z)
				Fx.ring(battle, np + Vector3(0, 0.1, 0), 1.4, Color(1.0, 0.7, 0.4), 0.22, 0.2)
		else:
			_lost_t = 0.0
	cooldown_t = maxf(0.0, cooldown_t - delta)
	ability_cd_t = maxf(0.0, ability_cd_t - delta)
	guard_broken_t = maxf(0.0, guard_broken_t - delta)
	guard_chip = maxf(0.0, guard_chip - 0.10 * delta)
	slow_t = maxf(0.0, slow_t - delta)
	offense_cd = maxf(0.0, offense_cd - delta)
	_support_t -= delta
	if role == "support" and _support_t <= 0.0 and not dead:
		_support_t = 7.0
		_do_cheer()
	vuln_t = maxf(0.0, vuln_t - delta)
	if slow_t <= 0.0:
		slow_amt = 0.0
	if vuln_t <= 0.0:
		vuln_amt = 0.0
	if bleed_t > 0.0 and not dead:
		bleed_t = maxf(0.0, bleed_t - delta)
		bleed_tick -= delta
		if bleed_tick <= 0.0:
			bleed_tick = 0.5
			var bd: float = bleed_dps * 0.5
			if bd > 0.0:
				var dealt_b: float = super.take_damage(bd, global_position + forward() * 1.0, 0.0, {"stun": 0.0, "guard_break": 0.0, "no_flinch": true, "dot": true})
				if dealt_b > 0.0 and not dead and battle != null:
					Fx.damage_number(battle, head_pos() + Vector3(0, 0.12, 0), int(round(dealt_b)), Color(0.86, 0.48, 1.0), false)
		if bleed_t <= 0.0:
			bleed_dps = 0.0
	target_timer -= delta
	strafe_t -= delta
	if strafe_t <= 0.0:
		strafe_t = randf_range(1.2, 2.8)
		strafe_dir = 1.0 if randf() < 0.5 else -1.0

	if target == null or not is_instance_valid(target) or target.dead or target.get("downed") == true:
		_pick_target()
		if target != null:
			target_timer = randf_range(1.6, 2.8)
	think_timer -= delta
	if think_timer <= 0.0:
		think_timer = 0.13 + randf() * 0.07
		_think()

	# Poise: light jabs (0.06) no longer cancel windups. Combo finishers (0.22) stagger
	# hall monitors; heavies (0.45) and specials (0.26) crack elites/bruisers; only a heavy
	# interrupts a leader's windup.
	var interrupt_threshold: float = 0.18
	if role == "elite":
		interrupt_threshold = 0.22
	elif role == "bruiser":
		interrupt_threshold = 0.24
	if is_leader:
		interrupt_threshold = 0.40
	if stun_t > interrupt_threshold and (state == "windup" or state == "ability_windup"):
		_cancel_attack_and_telegraph()
		state = "approach"
		state_t = 0.0
		double_pending = false

	var desired := Vector3.ZERO
	match state:
		"approach":
			desired = _desired_approach(delta)
		"windup":
			state_t += delta
			if target != null and is_instance_valid(target) and not target.dead:
				face_point(target.global_position, delta, 9.0)
			if state_t >= state_dur:
				if windup_kind == "ranged":
					_fire_at_target()
				else:
					_resolve_melee()
		"recover":
			state_t += delta
			if target != null and is_instance_valid(target) and not target.dead:
				face_point(target.global_position, delta, 5.0)
			if state_t >= state_dur:
				_end_recover()
		"ability_windup":
			state_t += delta
			if active_ability == "volley" and target != null and is_instance_valid(target) and not target.dead:
				face_point(target.global_position, delta, 4.0)
			elif active_ability == "slam":
				# stays committed to the marked ground
				pass
			if state_t >= state_dur:
				_execute_ability()
		"charging":
			state_t += delta
			desired = charge_dir * speed * CHARGE_SPEED_MULT
			_charge_contact_check()
			dust_t -= delta
			if dust_t <= 0.0:
				dust_t = 0.06
				Fx.burst(battle, global_position + Vector3(0, 0.25, 0), Color(0.85, 0.8, 0.7), 2, 1.0, 0.35, "fx_glow", 0.35, false)
			if state_t >= state_dur:
				_end_charge()
	if stun_t > 0.0:
		desired = Vector3.ZERO
	desired += sep_vec
	move_actor(delta, desired)
	if state != "charging":
		var spd: float = Vector2(velocity.x, velocity.z).length()
		model.set_locomotion(clampf(spd / 5.4, 0.0, 1.15))


# ------------------------------------------------------------------ targeting & movement
func _pick_target() -> void:
	if battle == null:
		target = null
		return
	var player = battle.player
	var best = null
	var best_score: float = INF
	if is_instance_valid(player) and not player.dead:
		var d: float = global_position.distance_to(player.global_position)
		best = player
		best_score = d if is_leader else d * 0.86
	for a in get_tree().get_nodes_in_group("allies"):
		if not is_instance_valid(a) or a.dead or a.get("downed") == true:
			continue
		var da: float = global_position.distance_to(a.global_position)
		var sc: float = da
		if is_leader:
			sc += 2.0
		if sc < best_score:
			best_score = sc
			best = a
	target = best


func dist_to_target() -> float:
	if target == null or not is_instance_valid(target):
		return 999.0
	var v: Vector3 = target.global_position - global_position
	v.y = 0.0
	return v.length()


func _ray_obstacle_dist(space: PhysicsDirectSpaceState3D, origin: Vector3, dir: Vector3, maxd: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * maxd)
	q.exclude = [get_rid()]
	q.collision_mask = 1
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return maxd
	var col = hit.get("collider", null)
	if col != null and col.has_method("take_damage"):
		return maxd  # actors aren't walls; walk through the scrum
	return origin.distance_to(hit.get("position", origin))


func _steer_clear(desired: Vector3) -> Vector3:
	# Local obstacle avoidance instead of teleporting: ray ahead, then fan out ±35..±135°
	# to slide around desks/counters/wall corners while keeping speed.
	if desired.length_squared() < 0.0001 or not is_inside_tree():
		return desired
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return desired
	var origin: Vector3 = global_position + Vector3(0, 0.55, 0)
	var dirn: Vector3 = desired.normalized()
	if _ray_obstacle_dist(space, origin, dirn, 1.9) >= 1.9:
		return desired
	var best_d: Vector3 = dirn
	var best_score: float = -9999.0
	for deg in [35.0, -35.0, 65.0, -65.0, 100.0, -100.0, 135.0, -135.0]:
		var cand: Vector3 = dirn.rotated(Vector3.UP, deg_to_rad(deg))
		var cd: float = _ray_obstacle_dist(space, origin, cand, 2.7)
		var score: float = cd - absf(deg) * 0.014
		if score > best_score:
			best_score = score
			best_d = cand
	return best_d * desired.length() * 0.92


func _desired_approach(delta: float) -> Vector3:
	if target == null or not is_instance_valid(target) or target.dead:
		return Vector3.ZERO
	var tpos: Vector3 = target.global_position
	var to_t: Vector3 = tpos - global_position
	to_t.y = 0.0
	var dist: float = to_t.length()
	var dir: Vector3 = to_t.normalized() if dist > 0.01 else forward()
	face_point(tpos, delta, 10.0)

	if role == "ranged":
		var desired := Vector3.ZERO
		if dist > attack_range * 0.95:
			desired = dir * move_speed()
		elif dist < keep_distance - 1.6:
			desired = -dir * move_speed()
		else:
			var perp: Vector3 = dir.cross(Vector3.UP) * strafe_dir
			desired = perp * move_speed() * 0.55
			if dist < keep_distance:
				desired += -dir * move_speed() * 0.3
		# ranged skirmishers give ground to allies too: go to the ring only if crowded
		if dist > 16.0:
			desired = dir * move_speed()
		return _steer_clear(desired)

	# melee types head for their assigned ring slot around the target
	var ang: float = slot_angle + battle.battle_time * 0.05 * (1.0 if int(get_instance_id()) % 2 == 0 else -1.0)
	var slot_pos := Vector3(tpos.x + cos(ang) * slot_radius, 0, tpos.z + sin(ang) * slot_radius)
	var to_slot: Vector3 = slot_pos - global_position
	to_slot.y = 0.0
	var ds: float = to_slot.length()
	var desired2 := Vector3.ZERO
	if ds > 0.38:
		desired2 = to_slot.normalized() * move_speed()
		# if we're stuck far away and already close enough to swing, just go straight at the target
		if dist <= attack_range + 0.3:
			desired2 = dir * move_speed() * 0.35
	elif dist > attack_range * 0.92:
		desired2 = dir * move_speed()
	return _steer_clear(desired2)


func move_speed() -> float:
	return speed * (1.0 - slow_amt) if slow_t > 0.0 else speed


func apply_status(kind: String, dur: float, amt: float) -> void:
	if battle == null or dead:
		return
	match kind:
		"bleed":
			if bleed_t <= 0.0:
				Fx.text_popup(battle, head_pos() + Vector3(0, 0.25, 0), "BLEED", Color(0.86, 0.48, 1.0), 0.0038, 0.55, 0.22)
			bleed_dps = maxf(bleed_dps, amt)
			bleed_t = maxf(bleed_t, dur)
			if bleed_tick <= 0.0:
				bleed_tick = 0.5
		"slow":
			if slow_t <= 0.0:
				Fx.text_popup(battle, head_pos() + Vector3(0, 0.25, 0), "SLOWED", Color(0.55, 0.86, 1.0), 0.0038, 0.55, 0.22)
			slow_amt = maxf(slow_amt, amt)
			slow_t = maxf(slow_t, dur)
		"vuln":
			if vuln_t <= 0.0:
				Fx.text_popup(battle, head_pos() + Vector3(0, 0.25, 0), "EXPOSED", Color(1.0, 0.72, 0.35), 0.0038, 0.55, 0.22)
			vuln_amt = maxf(vuln_amt, amt)
			vuln_t = maxf(vuln_t, dur)


func _think() -> void:
	# update soft separation once per think
	sep_vec = Vector3.ZERO
	for o in get_tree().get_nodes_in_group("enemies"):
		if o == self or not is_instance_valid(o) or o.dead:
			continue
		var d: Vector3 = global_position - o.global_position
		d.y = 0.0
		var dl: float = d.length()
		var min_d: float = (radius + float(o.radius)) * 0.85
		if dl > 0.01 and dl < min_d:
			sep_vec += d.normalized() * (min_d - dl) * 2.2

	# periodically reconsider the target so allies pull aggro naturally
	target_timer -= 0.15
	if target_timer <= 0.0:
		_pick_target()
		target_timer = randf_range(1.8, 3.2)
	if target == null or not is_instance_valid(target) or target.dead:
		return
	var dist: float = dist_to_target()
	if stun_t > 0.0 or state != "approach":
		return

	# leaders weave abilities into their melee cadence
	if is_leader and ability_cd_t <= 0.0 and not abilities.is_empty() and dist < 13.0 and dist > 1.3 and _has_line_of_sight(target):
		_start_ability()
		return

	if cooldown_t > 0.0:
		return
	if role == "ranged":
		if dist <= attack_range + 0.4 and _has_line_of_sight(target):
			_start_ranged_attack()
	else:
		if dist <= attack_range + 0.32 and _has_line_of_sight(target) and battle.request_attack_token(self):
			_start_melee_attack()


func _has_line_of_sight(t) -> bool:
	# walls only: quick ray at chest height
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var from: Vector3 = chest_pos()
	var to: Vector3 = t.chest_pos()
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit: Dictionary = space.intersect_ray(q)
	return hit.is_empty()


# ------------------------------------------------------------------ melee
func _start_melee_attack() -> void:
	windup_kind = "melee"
	state = "windup"
	state_t = 0.0
	state_dur = windup
	double_pending = double_strike and not _second_hit_active
	attack_scale = 0.72 if _second_hit_active else 1.0
	_second_hit_active = false
	model.cancel_attack()
	model.set_spin(false)
	model.play_attack(3 if (is_leader or role == "bruiser") else 0, windup + recover + 0.05)


var _second_hit_active: bool = false
var windup_kind: String = "melee"


func _resolve_melee() -> void:
	state = "recover"
	state_t = 0.0
	state_dur = recover
	cooldown_t = cooldown * randf_range(0.9, 1.15)
	if target == null or not is_instance_valid(target) or target.dead or target.get("downed") == true:
		Audio.sfx("swing_light", 0.8, -12.0)
		return
	var to: Vector3 = target.global_position - global_position
	to.y = 0.0
	var d: float = to.length()
	var in_arc: bool = true
	if attack_arc < 300.0 and d > 0.25:
		in_arc = rad_to_deg(forward().angle_to(to.normalized())) <= attack_arc * 0.5 + 22.0
	if d <= attack_range + 0.55 and in_arc and _has_line_of_sight(target):
		var raw: float = float(stats.get("damage", 8)) * attack_scale * randf_range(0.9, 1.12)
		var knock: float = (7.5 if (is_leader or role == "bruiser") else 4.2) * attack_scale
		var stun: float = 0.28 if (is_leader or role == "bruiser") else 0.1
		_deal_to_target(raw, knock, stun)
		Audio.sfx("swing_heavy" if (is_leader or role == "bruiser") else "swing_light", randf_range(0.8, 0.95), -8.0)
	else:
		Audio.sfx("swing_light", randf_range(0.75, 0.9), -14.0)


func _end_recover() -> void:
	if double_pending and target != null and is_instance_valid(target) and not target.dead and dist_to_target() <= attack_range + 0.7:
		double_pending = false
		_second_hit_active = true
		windup_kind = "melee"
		state = "windup"
		state_t = 0.0
		state_dur = 0.24
		model.cancel_attack()
		model.play_attack(1, 0.24 + recover * 0.7 + 0.05)
	else:
		state = "approach"
		state_t = 0.0
		double_pending = false
		battle.release_attack_token(self)


func _deal_to_target(raw: float, knock: float, stun: float) -> void:
	if target == null or not is_instance_valid(target) or target.dead:
		return
	var dealt: float = target.take_damage(raw, global_position, knock, {"stun": stun})
	if dealt > 0.0:
		Fx.hit(battle, target.chest_pos(), Color(1.0, 0.5, 0.38), is_leader or role == "bruiser")
		Fx.damage_number(battle, target.head_pos() + Vector3(0, 0.1, 0), int(round(dealt)), Color(1.0, 0.5, 0.42))
		if target.is_in_group("player") and offense_cd <= 0.0:
			var offs: Array = stats.get("offenses", [])
			if not offs.is_empty():
				offense_cd = 2.4 + randf() * 1.2
				Fx.text_popup(battle, target.head_pos() + Vector3(randf_range(-0.15, 0.15), 0.5, 0), str(offs[randi() % offs.size()]), Color(0.98, 0.84, 0.52), 0.0032, 1.0, 0.3)


# ------------------------------------------------------------------ ranged
func _start_ranged_attack() -> void:
	windup_kind = "ranged"
	state = "windup"
	state_t = 0.0
	state_dur = windup
	model.cancel_attack()
	model.play_attack(1, windup + recover + 0.05)
	Audio.sfx("swing_light", 1.2, -10.0)


func _do_cheer() -> void:
	if battle == null:
		return
	Fx.ring(battle, global_position, 4.6, Color(1.0, 0.8, 0.42), 0.4, 0.28)
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.5, 0), "HYPE UP!", Color(1.0, 0.86, 0.45), 0.0042, 1.6, 0.25)
	Audio.sfx("ui_confirm", 0.9, -5.0)
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e == self or e.dead:
			continue
		if e.global_position.distance_to(global_position) <= 5.6:
			e.hp = minf(float(e.max_hp), float(e.hp) + float(e.max_hp) * 0.12)


func _spawn_projectile(from_pos: Vector3, toward: Vector3, dmg: float, spd: float) -> void:
	var p := DodgeballProjectile.new()
	battle.add_child(p)
	var bounces: int = 1 if (int(stats.get("level", 1)) >= 10 and not is_leader) else 0
	p.setup(battle, from_pos, toward, spd, dmg, 2.8, "enemy", bounces)
	Audio.sfx("throw", randf_range(0.92, 1.08), -6.0)


func _relocate_near_target(tgt, radius: float) -> void:
	if battle == null or tgt == null or not is_instance_valid(tgt):
		return
	var base_ang: float = randf_range(0.0, TAU)
	for i in range(8):
		var ang: float = base_ang + float(i) * TAU / 8.0
		var cand: Vector3 = battle._clamp_inside_arena(tgt.global_position + Vector3(cos(ang), 0.0, sin(ang)) * radius)
		global_position = Vector3(cand.x, 0.02, cand.z)
		if _has_line_of_sight(tgt):
			Fx.ring(battle, cand + Vector3(0, 0.1, 0), 1.2, Color(1.0, 0.72, 0.4), 0.2, 0.18)
			return


func _do_grapple() -> void:
	var pl = battle.get("player") if battle != null else null
	if pl == null or not is_instance_valid(pl) or pl.dead:
		return
	if pl.global_position.distance_to(global_position) > 3.4:
		return
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.45, 0), "GOTCHA!", Color(1.0, 0.55, 0.35), 0.0045, 0.9, 0.3)
	Fx.ring(battle, global_position + Vector3(0, 1.0, 0), 1.4, Color(1.0, 0.55, 0.35), 0.28, 0.2)
	Audio.sfx("hit_heavy", 0.9, -3.0)
	pl.take_damage(float(stats.get("damage", 10)) * 0.9, global_position, 6.0, {"stun": 0.85})


func _fire_at_target() -> void:
	if target == null or not is_instance_valid(target) or target.dead:
		return
	if arch_id == "lobber":
		var from_p: Vector3 = chest_pos() + forward() * 0.5
		var aimp: Vector3 = Vector3(target.global_position.x + randf_range(-1.4, 1.4), 0.12, target.global_position.z + randf_range(-1.4, 1.4))
		var ft: float = 1.0
		var hv: Vector3 = Vector3(aimp.x - from_p.x, 0.0, aimp.z - from_p.z) / ft
		var gg: float = 18.0
		var lp := DodgeballProjectile.new()
		battle.add_child(lp)
		lp.setup(battle, from_p, aimp, 1.0, float(stats.get("damage", 8)) * 0.9, 3.0, "enemy", 0, gg, 2.6, float(stats.get("damage", 8)) * 1.15)
		lp.vel = Vector3(hv.x, 0.5 * gg * ft, hv.z)
		Fx.ring(battle, Vector3(aimp.x, 0.06, aimp.z), 2.3, Color(1.0, 0.62, 0.3), 0.2, 0.34)
		Audio.sfx("throw", 0.9, -7.0)
		state = "recover"
		state_t = 0.0
		state_dur = recover
		cooldown_t = cooldown * randf_range(0.9, 1.15)
		return
	var from_pos: Vector3 = chest_pos() + forward() * 0.7
	var to_t: Vector3 = target.chest_pos() - from_pos
	var dist: float = to_t.length()
	var spread: float = clampf(dist * 0.06, 0.35, 1.30)
	var aim: Vector3 = target.chest_pos() + Vector3(target.velocity.x, 0, target.velocity.z) * randf_range(0.03, 0.24)
	aim += Vector3(randf_range(-spread, spread), randf_range(-0.10, 0.22), randf_range(-spread, spread))
	_spawn_projectile(from_pos, aim, float(stats.get("damage", 8)) * 0.95, projectile_speed)
	state = "recover"
	state_t = 0.0
	state_dur = recover
	cooldown_t = cooldown * randf_range(0.9, 1.15)


# ------------------------------------------------------------------ leader abilities
func _start_ability() -> void:
	if battle != null:
		battle.release_attack_token(self)
	active_ability = str(abilities[ability_index % abilities.size()])
	ability_index += 1
	ability_cd_t = ability_cd * randf_range(0.88, 1.12)
	state = "ability_windup"
	state_t = 0.0
	ability_target_pos = target.global_position if (target != null and is_instance_valid(target)) else global_position
	_cleanup_telegraph()
	dust_t = 0.0
	match active_ability:
		"slam":
			state_dur = 0.95
			telegraph_node = Fx.telegraph_ring(battle, global_position, SLAM_RADIUS, state_dur, Color(1.0, 0.25, 0.2))
			battle.add_danger_zone({"kind": "circle", "pos": Vector3(global_position.x, 0, global_position.z), "radius": SLAM_RADIUS, "until": battle.battle_time + state_dur, "source": self})
			model.cancel_attack()
			model.play_attack(3, state_dur + 0.2)
			Audio.sfx("roar", 0.9, -3.0)
		"charge":
			state_dur = 0.72
			var dir: Vector3 = ability_target_pos - global_position
			dir.y = 0.0
			if dir.length() < 0.2:
				dir = forward()
			charge_dir = dir.normalized()
			var endp: Vector3 = global_position + charge_dir * CHARGE_DIST
			telegraph_node = Fx.telegraph_line(battle, global_position, endp, 1.9, state_dur, Color(1.0, 0.25, 0.2))
			battle.add_danger_zone({"kind": "lane", "from": Vector3(global_position.x, 0, global_position.z), "to": Vector3(endp.x, 0, endp.z), "radius": 1.2, "until": battle.battle_time + state_dur + 0.75, "source": self})
			model.cancel_attack()
			model.play_attack(3, state_dur + 0.2)
			Audio.sfx("roar", 1.05, -3.0)
		"volley":
			state_dur = 0.55
			model.cancel_attack()
			model.play_attack(1, state_dur + 0.2)
			Audio.sfx("roar", 1.15, -5.0)
		"sweep_spin":
			state_dur = 0.90
			telegraph_node = Fx.telegraph_ring(battle, global_position, 5.0, state_dur, Color(1.0, 0.55, 0.25))
			battle.add_danger_zone({"kind": "circle", "pos": Vector3(global_position.x, 0, global_position.z), "radius": 5.0, "until": battle.battle_time + state_dur, "source": self})
			model.cancel_attack()
			model.play_attack(3, state_dur + 0.2)
			Audio.sfx("swing_heavy", 0.9, -2.0)
		"double_charge":
			state_dur = 0.95
			var ddir: Vector3 = ability_target_pos - global_position
			ddir.y = 0.0
			if ddir.length() < 0.2:
				ddir = forward()
			charge_dir = ddir.normalized()
			var side: Vector3 = Vector3(-charge_dir.z, 0.0, charge_dir.x)
			for off in [-1.75, 1.75]:
				var fromp: Vector3 = global_position + side * off
				var endp2: Vector3 = fromp + charge_dir * 12.0
				Fx.telegraph_line(battle, fromp, endp2, 2.1, state_dur, Color(1.0, 0.35, 0.22))
				battle.add_danger_zone({"kind": "lane", "from": Vector3(fromp.x, 0, fromp.z), "to": Vector3(endp2.x, 0, endp2.z), "radius": 1.3, "until": battle.battle_time + state_dur, "source": self})
			model.cancel_attack()
			model.play_attack(3, state_dur + 0.2)
			Audio.sfx("roar", 1.05, -3.0)
		"tether_yank":
			state_dur = 0.65
			var tp: Vector3 = ability_target_pos
			Fx.telegraph_line(battle, global_position, tp, 0.55, state_dur, Color(1.0, 0.72, 0.3))
			model.cancel_attack()
			model.play_attack(0, state_dur + 0.2)
			Audio.sfx("swing_heavy", 0.85, -3.0)
		"meat_toss":
			state_dur = 0.60
			var tpos: Vector3 = ability_target_pos
			for i in range(5):
				var ang_m: float = float(i) * TAU / 5.0
				var mp: Vector3 = tpos + Vector3(cos(ang_m) * 3.4, 0, sin(ang_m) * 3.4)
				Fx.telegraph_ring(battle, Vector3(mp.x, 0.05, mp.z), 2.0, state_dur + 0.55, Color(1.0, 0.55, 0.3))
			model.cancel_attack()
			model.play_attack(1, state_dur + 0.2)
			Audio.sfx("throw", 0.85, -4.0)
		"budget_freeze":
			state_dur = 0.70
			telegraph_node = Fx.telegraph_ring(battle, global_position, 6.5, state_dur, Color(0.45, 0.65, 1.0))
			battle.add_danger_zone({"kind": "circle", "pos": Vector3(global_position.x, 0, global_position.z), "radius": 6.5, "until": battle.battle_time + state_dur, "source": self})
			model.cancel_attack()
			model.play_attack(3, state_dur + 0.2)
			Audio.sfx("ui_back", 0.85, -3.0)
		"detention_ring":
			state_dur = 0.85
			var dpos: Vector3 = ability_target_pos
			for i in range(4):
				var ang_d: float = float(i) * PI * 0.5 + 0.4
				var cp: Vector3 = dpos + Vector3(cos(ang_d) * 4.0, 0, sin(ang_d) * 4.0)
				Fx.telegraph_ring(battle, Vector3(cp.x, 0.05, cp.z), 2.6, state_dur + 0.3 + i * 0.18, Color(1.0, 0.4, 0.32))
				battle.add_danger_zone({"kind": "circle", "pos": Vector3(cp.x, 0, cp.z), "radius": 2.6, "until": battle.battle_time + state_dur + 0.8 + i * 0.18, "source": self})
			model.cancel_attack()
			model.play_attack(3, state_dur + 0.2)
			Audio.sfx("ui_click", 0.8, -3.0)
		"checkpoint_guard":
			state_dur = 0.65
			var fwd: Vector3 = forward()
			Fx.telegraph_line(battle, global_position, global_position + fwd * 6.2, 1.7, state_dur, Color(0.45, 0.86, 1.0))
			battle.add_danger_zone({"kind": "lane", "from": Vector3(global_position.x, 0, global_position.z), "to": Vector3(global_position.x + fwd.x * 6.2, 0, global_position.z + fwd.z * 6.2), "radius": 1.2, "until": battle.battle_time + state_dur, "source": self})
			model.cancel_attack()
			model.play_attack(3, state_dur + 0.2)
			Audio.sfx("ui_confirm", 0.8, -3.0)
		"floor_polish":
			state_dur = 0.70
			var ppos: Vector3 = ability_target_pos
			for i in range(3):
				var ang_f: float = float(i) * TAU / 3.0
				var fp: Vector3 = ppos + Vector3(cos(ang_f) * 3.1, 0, sin(ang_f) * 3.1)
				Fx.telegraph_ring(battle, Vector3(fp.x, 0.05, fp.z), 3.0, state_dur + 0.15, Color(0.6, 0.9, 1.0))
			model.cancel_attack()
			model.play_attack(1, state_dur + 0.2)
			Audio.sfx("ui_back", 0.95, -5.0)
		"coin_barrage":
			state_dur = 0.50
			model.cancel_attack()
			model.play_attack(1, state_dur + 0.2)
			Audio.sfx("ui_confirm", 0.9, -5.0)
		"citation_strike":
			state_dur = 0.70
			var cpos: Vector3 = ability_target_pos
			for i in range(3):
				Fx.telegraph_ring(battle, Vector3(cpos.x, 0.05, cpos.z), 2.3, state_dur + 0.55 + i * 0.3, Color(1.0, 0.85, 0.35))
			model.cancel_attack()
			model.play_attack(1, state_dur + 0.2)
			Audio.sfx("ui_click", 0.8, -4.0)
		_:
			state_dur = 0.6
	model.set_locomotion(0.0)


func _execute_ability() -> void:
	_cleanup_telegraph()
	match active_ability:
		"slam":
			_do_slam()
			state = "recover"
			state_t = 0.0
			state_dur = 0.62
		"charge":
			state = "charging"
			state_t = 0.0
			state_dur = CHARGE_DIST / (speed * CHARGE_SPEED_MULT)
			charge_start = global_position
			charge_prev = global_position
			charge_hit.clear()
			Audio.sfx("dash", 0.7, 0.0)
		"volley":
			_do_volley()
			state = "recover"
			state_t = 0.0
			state_dur = 0.45
		"sweep_spin":
			ability_casts["sweep_spin"] = int(ability_casts.get("sweep_spin", 0)) + 1
			_do_sweep_spin()
			state = "recover"
			state_t = 0.0
			state_dur = 0.65
		"double_charge":
			ability_casts["double_charge"] = int(ability_casts.get("double_charge", 0)) + 1
			_do_double_charge()
			state = "recover"
			state_t = 0.0
			state_dur = 0.8
		"tether_yank":
			ability_casts["tether_yank"] = int(ability_casts.get("tether_yank", 0)) + 1
			_do_tether_yank()
			state = "recover"
			state_t = 0.0
			state_dur = 0.55
		"meat_toss":
			ability_casts["meat_toss"] = int(ability_casts.get("meat_toss", 0)) + 1
			_do_meat_toss()
			state = "recover"
			state_t = 0.0
			state_dur = 0.45
		"budget_freeze":
			ability_casts["budget_freeze"] = int(ability_casts.get("budget_freeze", 0)) + 1
			_do_budget_freeze()
			state = "recover"
			state_t = 0.0
			state_dur = 0.45
		"detention_ring":
			ability_casts["detention_ring"] = int(ability_casts.get("detention_ring", 0)) + 1
			_do_detention_ring()
			state = "recover"
			state_t = 0.0
			state_dur = 0.4
		"checkpoint_guard":
			ability_casts["checkpoint_guard"] = int(ability_casts.get("checkpoint_guard", 0)) + 1
			_do_checkpoint_guard()
			state = "recover"
			state_t = 0.0
			state_dur = 0.35
		"floor_polish":
			ability_casts["floor_polish"] = int(ability_casts.get("floor_polish", 0)) + 1
			_do_floor_polish()
			state = "recover"
			state_t = 0.0
			state_dur = 0.4
		"coin_barrage":
			ability_casts["coin_barrage"] = int(ability_casts.get("coin_barrage", 0)) + 1
			_do_coin_barrage()
			state = "recover"
			state_t = 0.0
			state_dur = 0.5
		"citation_strike":
			ability_casts["citation_strike"] = int(ability_casts.get("citation_strike", 0)) + 1
			_do_citation_strike()
			state = "recover"
			state_t = 0.0
			state_dur = 0.45
		_:
			state = "approach"


func _ability_victims() -> Array:
	var out: Array = []
	if battle == null:
		return out
	for v in [battle.player]:
		if is_instance_valid(v) and not v.dead:
			out.append(v)
	for a in get_tree().get_nodes_in_group("allies"):
		if is_instance_valid(a) and not a.dead and a.get("downed") != true:
			out.append(a)
	return out


func _seg_dist_xz(p: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab := b2 - a2
	var t: float = 0.0 if ab.length_squared() < 0.0001 else clampf((p2 - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)


func _ability_damage_hit(v, raw: float, from_pos: Vector3, knock: float, stun: float = 0.25) -> void:
	if not is_instance_valid(v) or v.dead or v.get("downed") == true:
		return
	var dealt: float = float(v.take_damage(raw, from_pos, knock, {"stun": stun}))
	if dealt > 0.0:
		Fx.hit(battle, v.chest_pos(), Color(1.0, 0.55, 0.35), true)
		Fx.damage_number(battle, v.head_pos() + Vector3(0, 0.1, 0), int(round(raw)), Color(1.0, 0.55, 0.4))


func _delayed_blast(pos: Vector3, radius: float, dmg: float, delay: float) -> void:
	await get_tree().create_timer(delay, true, false, false).timeout
	if dead or battle == null or not is_instance_valid(battle) or not is_instance_valid(self):
		return
	Fx.ring(battle, Vector3(pos.x, 0.08, pos.z), radius, Color(1.0, 0.45, 0.3), 0.32, 0.2)
	Fx.burst(battle, Vector3(pos.x, 0.2, pos.z), Color(1.0, 0.6, 0.35), 8, 3.2, 0.3, "fx_spark", 0.45)
	Audio.sfx("slam", 0.7, -5.0)
	for v in _ability_victims():
		if Vector2(v.global_position.x - pos.x, v.global_position.z - pos.z).length() <= radius + float(v.radius) * 0.5:
			_ability_damage_hit(v, dmg, pos, 5.0, 0.25)


func _do_sweep_spin() -> void:
	var center: Vector3 = global_position
	var raw: float = float(stats.get("damage", 12)) * 1.35
	Fx.ring(battle, center, 5.3, Color(1.0, 0.55, 0.25), 0.5, 0.16)
	Fx.ring(battle, center, 3.2, Color(1.0, 0.86, 0.5), 0.36, 0.24)
	Fx.burst(battle, center + Vector3(0, 0.3, 0), Color(1.0, 0.75, 0.4), 14, 5.0, 0.34, "fx_spark", 0.5)
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.45, 0), "BROOM SWEEP!", Color(1.0, 0.7, 0.35), 0.0042, 1.2, 0.25)
	Audio.sfx("slam", 0.9, -2.0)
	battle.add_shake(0.55)
	for v in _ability_victims():
		var to: Vector3 = v.global_position - center
		to.y = 0.0
		var d: float = to.length()
		if d <= 6.2 and d > 0.05:
			v.velocity += (-to.normalized()) * 7.5   # vacuum pull
		if d <= 4.8:
			_ability_damage_hit(v, raw, center, 10.0, 0.42)


func _do_double_charge() -> void:
	var ddir: Vector3 = (ability_target_pos - global_position)
	ddir.y = 0.0
	if ddir.length() < 0.2:
		ddir = forward()
	ddir = ddir.normalized()
	var side: Vector3 = Vector3(-ddir.z, 0.0, ddir.x)
	var raw: float = float(stats.get("damage", 12)) * 1.15
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.45, 0), "BUS ROUTE!", Color(1.0, 0.72, 0.3), 0.0042, 1.2, 0.25)
	Audio.sfx("roar", 1.0, -2.0)
	battle.add_shake(0.55)
	for off in [-1.75, 1.75]:
		var a: Vector3 = global_position + side * off
		var b: Vector3 = a + ddir * 12.0
		Fx.burst(battle, Vector3(a.x, 0.3, a.z), Color(1.0, 0.7, 0.35), 6, 2.5, 0.3, "fx_spark", 0.45)
		Fx.ring(battle, Vector3(b.x, 0.08, b.z), 2.0, Color(1.0, 0.5, 0.3), 0.3, 0.22)
		for v in _ability_victims():
			if _seg_dist_xz(v.global_position, a, b) <= 1.9 + float(v.radius) * 0.4:
				_ability_damage_hit(v, raw, a, 8.5, 0.32)
	# the bus blows through to the end of the lane
	var endp: Vector3 = battle._clamp_inside_arena(global_position + ddir * 8.5)
	global_position = Vector3(endp.x, global_position.y, endp.z)


func _do_tether_yank() -> void:
	if target == null or not is_instance_valid(target) or target.dead:
		return
	var to: Vector3 = global_position - target.global_position
	to.y = 0.0
	var d: float = to.length()
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.45, 0), "GET OVER HERE!", Color(1.0, 0.7, 0.35), 0.0042, 1.2, 0.25)
	Fx.ring(battle, global_position, 2.0, Color(1.0, 0.75, 0.3), 0.3, 0.22)
	Audio.sfx("swing_heavy", 0.9, -3.0)
	if d > 11.5 or d < 0.1:
		return
	var pull: Vector3 = to.normalized()
	target.velocity += pull * 13.0
	if target.has_method("apply_status"):
		target.apply_status("slow", 2.2, 0.35)
	if d <= 3.6:
		_ability_damage_hit(target, float(stats.get("damage", 12)) * 0.95, global_position, 7.0, 0.4)


func _lob_ball(at: Vector3, dmg: float) -> void:
	var from_p: Vector3 = chest_pos() + forward() * 0.4
	var lp := DodgeballProjectile.new()
	battle.add_child(lp)
	lp.setup(battle, from_p, at, 1.0, dmg, 2.8, "enemy", 0, 17.0, 1.9, dmg * 0.95)
	var ft: float = 0.85
	var hv: Vector3 = Vector3(at.x - from_p.x, 0.0, at.z - from_p.z) / ft
	lp.vel = Vector3(hv.x, 0.5 * 17.0 * ft + 1.2, hv.z)


func _do_meat_toss() -> void:
	var tp: Vector3 = battle.player.global_position if battle != null and is_instance_valid(battle.player) else ability_target_pos
	var dmg: float = float(stats.get("damage", 12)) * 0.62
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.45, 0), "MYSTERY MEAT!", Color(1.0, 0.72, 0.35), 0.0042, 1.2, 0.25)
	Audio.sfx("throw", 0.9, -4.0)
	for i in range(5):
		var ang_m: float = float(i) * TAU / 5.0 + randf_range(-0.25, 0.25)
		var at: Vector3 = tp + Vector3(cos(ang_m) * 3.4, 0, sin(ang_m) * 3.4)
		_lob_ball(at, dmg)
		Fx.ring(battle, Vector3(at.x, 0.06, at.z), 2.0, Color(1.0, 0.55, 0.3), 0.24, 0.3)


func _do_budget_freeze() -> void:
	var center: Vector3 = global_position
	Fx.ring(battle, center, 6.5, Color(0.45, 0.65, 1.0), 0.45, 0.2)
	Fx.ring(battle, center, 2.4, Color(0.75, 0.88, 1.0), 0.32, 0.24)
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.45, 0), "BUDGET CUTS!", Color(0.55, 0.75, 1.0), 0.0042, 1.2, 0.25)
	Audio.sfx("ui_back", 0.9, -2.0)
	var pl = battle.player if battle != null else null
	if pl != null and is_instance_valid(pl) and not pl.dead:
		var d: float = pl.global_position.distance_to(center)
		if d <= 6.5:
			pl.hype = maxf(0.0, float(pl.hype) - 35.0)
			pl.heal_cd = maxf(float(pl.heal_cd), 5.0)   # snacks embargoed
			if pl.has_method("apply_status"):
				pl.apply_status("slow", 3.0, 0.35)
			_ability_damage_hit(pl, float(stats.get("damage", 12)) * 0.45, center, 3.0, 0.25)


func _do_detention_ring() -> void:
	var tp: Vector3 = battle.player.global_position if battle != null and is_instance_valid(battle.player) else ability_target_pos
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.45, 0), "DETENTION!", Color(1.0, 0.5, 0.35), 0.0042, 1.2, 0.25)
	Audio.sfx("ui_click", 0.9, -2.0)
	for i in range(4):
		var ang_d: float = float(i) * PI * 0.5 + 0.4
		var cp: Vector3 = tp + Vector3(cos(ang_d) * 4.0, 0, sin(ang_d) * 4.0)
		_delayed_blast(cp, 2.6, float(stats.get("damage", 12)) * 0.85, 0.35 + i * 0.18)


func _do_checkpoint_guard() -> void:
	ward_t = 4.0
	var fwd: Vector3 = forward()
	var a: Vector3 = global_position
	var b: Vector3 = a + fwd * 6.2
	var raw: float = float(stats.get("damage", 12)) * 1.0
	Fx.ring(battle, global_position, 2.2, Color(0.45, 0.86, 1.0), 0.34, 0.22)
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.45, 0), "CHECKPOINT!", Color(0.55, 0.9, 1.0), 0.0042, 1.2, 0.25)
	Audio.sfx("ui_confirm", 0.9, -2.0)
	for v in _ability_victims():
		if _seg_dist_xz(v.global_position, a, b) <= 1.7 + float(v.radius) * 0.4:
			_ability_damage_hit(v, raw, a, 6.5, 0.3)


func _do_floor_polish() -> void:
	var tp: Vector3 = battle.player.global_position if battle != null and is_instance_valid(battle.player) else ability_target_pos
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.45, 0), "FLOOR'S WET!", Color(0.62, 0.9, 1.0), 0.0042, 1.2, 0.25)
	Audio.sfx("bounce", 0.85, -2.0)
	var spots: Array = [tp]
	for i in range(2):
		var ang_f: float = float(i) * PI + randf_range(-0.4, 0.4)
		spots.append(tp + Vector3(cos(ang_f) * 3.2, 0, sin(ang_f) * 3.2))
	for sp in spots:
		Fx.ring(battle, Vector3(sp.x, 0.06, sp.z), 3.0, Color(0.6, 0.9, 1.0), 0.4, 0.26)
		if battle != null and battle.has_method("add_danger_zone"):
			battle.add_danger_zone({"kind": "circle", "pos": Vector3(sp.x, 0, sp.z), "radius": 3.0, "until": battle.battle_time + 4.5, "source": self})
		for v in _ability_victims():
			if Vector2(v.global_position.x - sp.x, v.global_position.z - sp.z).length() <= 3.0 + float(v.radius) * 0.4:
				if v.has_method("apply_status"):
					v.apply_status("slow", 3.5, 0.45)
				_ability_damage_hit(v, float(stats.get("damage", 12)) * 0.35, Vector3(sp.x, 0, sp.z), 2.0, 0.15)


func _do_coin_barrage() -> void:
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.45, 0), "INSERT COIN!", Color(1.0, 0.85, 0.35), 0.0042, 1.2, 0.25)
	Audio.sfx("ui_confirm", 1.0, -3.0)
	var base_dir: Vector3 = ability_target_pos - global_position
	base_dir.y = 0.0
	if base_dir.length() < 0.3:
		base_dir = forward()
	base_dir = base_dir.normalized()
	var raw: float = float(stats.get("damage", 12)) * 0.5
	for wave in range(3):
		for k in [-1.0, 0.0, 1.0]:
			var ang_c: float = deg_to_rad(k * 10.0 + float(wave) * 7.0)
			var d: Vector3 = base_dir.rotated(Vector3.UP, ang_c)
			var from_p: Vector3 = chest_pos() + forward() * 0.4
			var lp := DodgeballProjectile.new()
			battle.add_child(lp)
			lp.setup(battle, from_p, from_p + d * 9.0, 14.5 + wave * 2.0, raw, 3.4, "enemy", 2)
	Audio.sfx("throw", 1.0, -4.0)


func _do_citation_strike() -> void:
	var pl = battle.player if battle != null else null
	var tp: Vector3 = pl.global_position if pl != null and is_instance_valid(pl) else ability_target_pos
	var vel: Vector3 = pl.velocity if pl != null and is_instance_valid(pl) else Vector3.ZERO
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.45, 0), "CITATION!", Color(1.0, 0.86, 0.35), 0.0042, 1.2, 0.25)
	Audio.sfx("ui_click", 0.9, -2.0)
	var dmg: float = float(stats.get("damage", 12)) * 0.85
	for i in range(3):
		var at: Vector3 = tp + Vector3(vel.x, 0, vel.z) * (0.35 + i * 0.35)
		at = battle._clamp_inside_arena(at)
		if battle.has_method("add_danger_zone"):
			battle.add_danger_zone({"kind": "circle", "pos": Vector3(at.x, 0, at.z), "radius": 2.3, "until": battle.battle_time + 0.4 + i * 0.3, "source": self})
		_delayed_blast(at, 2.3, dmg, 0.35 + i * 0.3)


func _do_slam() -> void:
	var raw: float = float(stats.get("damage", 12)) * 1.55
	var center: Vector3 = global_position
	Fx.ring(battle, center, SLAM_RADIUS + 0.4, Color(1.0, 0.38, 0.25), 0.5, 0.15)
	Fx.ring(battle, center, SLAM_RADIUS * 0.62, Color(1.0, 0.82, 0.4), 0.36, 0.3)
	Fx.burst(battle, center + Vector3(0, 0.25, 0), Color(1.0, 0.65, 0.3), 16, 5.0, 0.34, "fx_spark", 0.55)
	Audio.sfx("slam", 1.0, 0.0)
	battle.add_shake(0.75)
	var victims: Array = [battle.player]
	victims.append_array(get_tree().get_nodes_in_group("allies"))
	for v in victims:
		if not is_instance_valid(v) or v.dead or v.get("downed") == true:
			continue
		var to: Vector3 = v.global_position - center
		to.y = 0.0
		if to.length() <= SLAM_RADIUS + float(v.radius) * 0.4:
			v.take_damage(raw, center, 11.0, {"stun": 0.4})
			Fx.hit(battle, v.chest_pos(), Color(1.0, 0.45, 0.3), true)
			Fx.damage_number(battle, v.head_pos() + Vector3(0, 0.1, 0), int(round(raw)), Color(1.0, 0.45, 0.35))


func _do_volley() -> void:
	var base_dir: Vector3 = ability_target_pos - chest_pos()
	base_dir.y = 0.0
	if base_dir.length() < 0.5:
		base_dir = forward()
	base_dir = base_dir.normalized()
	var count: int = 5
	var dmg: float = float(stats.get("damage", 10)) * 0.72
	for i in range(count):
		var ang: float = deg_to_rad(-36.0 + i * 18.0 + randf_range(-2.8, 2.8))
		var d: Vector3 = base_dir.rotated(Vector3.UP, ang)
		var aim: Vector3 = chest_pos() + d * 9.0
		aim.y = 1.05 + randf_range(-0.14, 0.14)
		aim += d.cross(Vector3.UP) * randf_range(-0.7, 0.7)
		_spawn_projectile(chest_pos() + d * 0.7, aim, dmg, 12.5)
	Fx.burst(battle, chest_pos(), Color(1.0, 0.7, 0.4), 8, 1.6, 0.28, "fx_spark", 0.4)
	battle.add_shake(0.2)


func _charge_contact_check() -> void:
	var check_list: Array = [battle.player]
	check_list.append_array(get_tree().get_nodes_in_group("allies"))
	for v in check_list:
		if not is_instance_valid(v) or v.dead or v.get("downed") == true:
			continue
		var vid: int = v.get_instance_id()
		if charge_hit.has(vid):
			continue
		var vp: Vector3 = Vector3(v.global_position.x, 0, v.global_position.z)
		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(vp, Vector3(charge_prev.x, 0, charge_prev.z), Vector3(global_position.x, 0, global_position.z))
		if closest.distance_to(vp) <= 1.25 + float(v.radius) * 0.5:
			charge_hit[vid] = true
			var raw: float = float(stats.get("damage", 12)) * 1.35
			v.take_damage(raw, charge_prev, 10.0, {"stun": 0.3})
			Fx.hit(battle, v.chest_pos(), Color(1.0, 0.5, 0.3), true)
			Fx.damage_number(battle, v.head_pos() + Vector3(0, 0.1, 0), int(round(raw)), Color(1.0, 0.45, 0.35))
			battle.add_shake(0.45)
	charge_prev = global_position
	if global_position.distance_to(charge_start) > CHARGE_DIST + 0.5:
		_end_charge()


func _end_charge() -> void:
	if state != "charging":
		return
	state = "recover"
	state_t = 0.0
	state_dur = 0.5
	model.cancel_attack()
	Fx.ring(battle, global_position, 2.0, Color(0.9, 0.8, 0.65), 0.3, 0.3)
	# Officer Marge: "Walk. Don't run." — after every charge she stops to write herself a ticket.
	if leader_id == "officer_marge":
		state_dur = 3.0
		Fx.text_popup(battle, head_pos() + Vector3(0, 0.45, 0), "TICKET: RUNNING IN HALLWAY", Color(1.0, 0.88, 0.55), 0.0042, 2.4, 0.25)
		Fx.ring(battle, global_position, 1.5, Color(1.0, 0.86, 0.5), 0.45, 0.2)
		Audio.sfx("ui_click", 0.85, -3.0)


# ------------------------------------------------------------------ damage / death
func take_damage(amount: float, from_pos: Vector3, knock_force: float = 0.0, opts: Dictionary = {}) -> float:
	if dead:
		return 0.0
	if vuln_t > 0.0:
		amount *= 1.0 + vuln_amt
	if ward_t > 0.0 and not bool(opts.get("dot", false)):
		amount *= 0.45
		if battle != null and randf() < 0.18:
			Fx.text_popup(battle, head_pos() + Vector3(0, 0.4, 0), "HALL PASS DENIED", Color(0.62, 0.9, 1.0), 0.0040, 0.7, 0.2)
	if admin_shield_t > 0.0 and not bool(opts.get("dot", false)):
		amount *= 0.18
		if battle != null and randf() < 0.25:
			Fx.text_popup(battle, head_pos() + Vector3(0, 0.4, 0), "PERMISSION DENIED", Color(0.7, 0.86, 1.0), 0.0040, 0.7, 0.2)
	if arch_id == "grappler" and not dead and not bool(opts.get("dot", false)):
		var is_heav: bool = float(opts.get("guard_break", 0.0)) >= 0.3 or knock_force >= 1.6
		if is_heav:
			_grapple_hits = 0
		else:
			_grapple_hits += 1
			if _grapple_hits >= 3 and _grapple_cd <= 0.0 and battle != null:
				_grapple_hits = 0
				_grapple_cd = 4.0
				_do_grapple()
	# Honor Prefects (elite) read the room: frontal light hits bounce off their guard for 22%
	# damage with no stagger. A heavy / special guard-break (>= 0.3) or a flank opens them up.
	if role == "elite" and guard_broken_t <= 0.0 and stun_t <= 0.04 and not bool(opts.get("dot", false)):
		var att: Vector3 = from_pos - global_position
		att.y = 0.0
		if att.length() > 0.05 and forward().dot(att.normalized()) > 0.35:
			var gb: float = float(opts.get("guard_break", 0.0))
			if gb < 0.3:
				var o2: Dictionary = opts.duplicate()
				o2["stun"] = 0.0
				o2["guard_break"] = 0.0
				var blocked: float = super.take_damage(amount * 0.22, from_pos, knock_force * 0.15, o2)
				if blocked > 0.0 and not dead and battle != null:
					model.flash(0.28, 0.06)
					Audio.sfx("hit_heavy", 0.62, -6.0)
					guard_chip += 0.12
					if guard_chip >= 0.36:
						guard_chip = 0.0
						guard_broken_t = 2.8
						Fx.text_popup(battle, head_pos() + Vector3(0, 0.42, 0), "GUARD BREAK!", Color(1.0, 0.82, 0.35), 0.0045, 0.95, 0.3)
						Fx.ring(battle, global_position, 1.9, Color(1.0, 0.78, 0.35), 0.32, 0.15)
						Audio.sfx("crit", 0.9, -3.0)
					else:
						Fx.text_popup(battle, head_pos() + Vector3(0, 0.36, 0), "GUARD", Color(0.72, 0.86, 1.0), 0.0040, 0.6, 0.25)
				return blocked
			guard_chip = 0.0
			guard_broken_t = 2.8
			if battle != null:
				Fx.text_popup(battle, head_pos() + Vector3(0, 0.42, 0), "GUARD BREAK!", Color(1.0, 0.82, 0.35), 0.0045, 0.95, 0.3)
				Fx.ring(battle, global_position, 1.9, Color(1.0, 0.78, 0.35), 0.32, 0.15)
				Audio.sfx("crit", 0.9, -3.0)
	var dealt: float = super.take_damage(amount, from_pos, knock_force, opts)
	if dealt > 0.0 and not dead:
		if not summoned and summon_threshold > 0.0 and hp <= max_hp * summon_threshold:
			_do_summon()
		if is_leader and not enraged and hp <= max_hp * 0.22:
			_start_enrage()
	return dealt


func _start_enrage() -> void:
	enraged = true
	speed *= 1.10
	cooldown *= 0.85
	ability_cd *= 0.80
	windup *= 0.94
	ability_cd_t = minf(ability_cd_t, 2.2)
	Audio.sfx("roar", 1.05, -2.0)
	Fx.ring(battle, global_position, 4.8, Color(1.0, 0.32, 0.22), 0.75, 0.18)
	Fx.ring(battle, global_position, 3.2, Color(1.0, 0.7, 0.3), 0.6, 0.12)
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.62, 0), "ENRAGED!", Color(1.0, 0.42, 0.28), 0.005, 1.15, 0.45)
	if battle != null and battle.hud != null:
		battle.hud.quick_feed("%s is ENRAGED — faster abilities, no mercy!" % str(stats.get("name", "The boss")), Color(1.0, 0.55, 0.42))


func _do_summon() -> void:
	summoned = true
	var add_arch: String = str(stats.get("summon_arch", "hall_monitor"))
	Audio.sfx("roar", 0.8, -1.0)
	Fx.ring(battle, global_position, 4.0, Color(0.8, 0.35, 0.95), 0.6, 0.15)
	Fx.text_popup(battle, head_pos() + Vector3(0, 0.7, 0), "BACKUP!", Color(1.0, 0.72, 0.35), 0.0045, 1.0, 0.3)
	battle.summon_adds(self, add_arch, 3)


func _cancel_attack_and_telegraph() -> void:
	model.cancel_attack()
	battle.release_attack_token(self)
	_cleanup_telegraph()
	if state == "ability_windup" or state == "charging":
		battle.remove_zones_from(self)
		state = "approach"
		state_t = 0.0


func _cleanup_telegraph() -> void:
	if is_instance_valid(telegraph_node):
		telegraph_node.queue_free()
	telegraph_node = null


func on_death(from_pos: Vector3, opts: Dictionary) -> void:
	if dead:
		return
	if battle != null:
		battle.release_attack_token(self)
	_cleanup_telegraph()
	battle.remove_zones_from(self)
	model.set_spin(false)
	var rcol: Color = Color(0.78, 0.42, 0.34)
	if leader_id == "principal_powers":
		rcol = Color(0.66, 0.5, 0.86)
	elif is_leader:
		rcol = Color(0.86, 0.68, 0.32)
	elif role == "dodgeballer":
		rcol = Color(0.82, 0.32, 0.3)
	var rdir: Vector3 = global_position - from_pos
	rdir.y = 0.0
	if rdir.length() > 0.01:
		rdir = rdir.normalized()
	if model != null:
		Ragdoll.spawn_character(battle, model.model_name, model.mat, global_position, rotation.y, rdir * 2.6 + Vector3(0, 1.2, 0), is_leader or role == "bruiser", float(model_scale))
	super.on_death(from_pos, opts)
	if model != null:
		model.visible = false
