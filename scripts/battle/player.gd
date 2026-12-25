class_name Player
extends Actor
## Third-person player controller: camera-relative movement, dash, 3-hit light combo,
## heavy crowd-breaker, HYPE-powered Hall Storm special, snacks, weapon-driven stats and
## an optional autopilot used for automated playtests and demo capture.

const LIGHT_DUR := [0.33, 0.33, 0.43]
const LIGHT_MULT := [0.95, 1.02, 1.28]
const LIGHT_KNOCK := [1.0, 1.1, 1.75]
const LIGHT_ARC_BONUS := [0.0, 6.0, 26.0]
const LIGHT_REACH_BONUS := [0.0, 0.05, 0.18]
const HEAVY_MULT := 1.95
const SPECIAL_DUR := 1.15
const SPECIAL_PULSE_TIMES := [0.18, 0.52, 0.86]
const SPECIAL_RADIUS := 4.4
const SPECIAL_PULSE_MULT := 0.82

enum Atk { NONE, LIGHT, HEAVY, SPECIAL }

var stats: Dictionary = {}
var autoplay: bool = false

# camera
var camera_rig: Node3D
var cam_arm: SpringArm3D
var cam: Camera3D
var cam_yaw: float = 0.0
var cam_pitch: float = 0.28
var cam_dist: float = 5.4

# attack state
var atk_state: int = Atk.NONE
var atk_t: float = 0.0
var atk_dur: float = 0.3
var atk_hit_time: float = 0.12
var atk_hit_done: bool = false
var atk_style: int = 0
var atk_pulses_done: int = 0
var combo_next: int = 0
var combo_window_t: float = 0.0
var atk_queued: String = ""
var atk_buffer_t: float = 0.0

# movement abilities
var dash_t: float = 0.0
var dash_cd: float = 0.0
var dash_dir: Vector3 = Vector3.ZERO
var dash_fx_t: float = 0.0
# platforming movement (Atlyss / Pseudoregalia-inspired)
var jump_buffer_t: float = 0.0
var coyote_t: float = 0.0
var jumps_left: int = 1
var wall_jump_cd: float = 0.0
var mantle_cd: float = 0.0
var air_dash_available: bool = true
var sprinting: bool = false
var heelys_on: bool = false
var input_swapped_t: float = 0.0
var air_slam_active: bool = false
var perfect_cd: float = 0.0
var damage_taken: float = 0.0
var _last_hp: float = 1.0
var empowered_t: float = 0.0
var last_ender: String = ""
var ender_counts: Dictionary = {}
var _mash_count: int = 0
var _mash_t: float = 0.0
var _was_on_floor: bool = true
var _fall_v: float = 0.0
var whirl_pending: float = 0.0
var _whisper_feed_cd: float = 0.0
var _whirl_cd: float = 0.0
var _tackle_hits: Dictionary = {}
var heal_cd: float = 0.0
var snacks_left: int = 1
var hype: float = 0.0

# autoplay
var _ai_t: float = 0.0
var _ai_heavy_cd: float = 0.0
var _ai_dash_cd: float = 0.0
var _ai_move: Vector3 = Vector3.ZERO
var _ai_light: bool = false
var _ai_heavy: bool = false
var _ai_special: bool = false
var _ai_dash: bool = false
var _ai_heal: bool = false
var _ai_interact: bool = false
var _ai_strafe_sign: float = 1.0
var _ai_strafe_t: float = 0.0


func setup_player(p_battle, p_autoplay: bool = false) -> void:
	battle = p_battle
	autoplay = p_autoplay
	stats = Game.get_stats()
	team = "player"
	model_scale = 1.0
	radius = 0.4
	gravity = 30.0
	max_hp = float(stats.max_hp)
	hp = max_hp
	snacks_left = int(stats.snacks)
	defense_reduction = float(stats.damage_reduction)
	_last_hp = max_hp
	_last_hp = hp
	knock_resist = 0.55
	invuln_after = 0.22
	setup_actor("player", "player", 1.0, str(stats.weapon_model), 0.4)
	_build_camera()
	Game.stats_changed.connect(_on_stats_changed)


func _build_camera() -> void:
	camera_rig = Node3D.new()
	camera_rig.name = "CameraRig"
	camera_rig.top_level = true
	battle.add_child(camera_rig)
	cam_arm = SpringArm3D.new()
	cam_arm.spring_length = cam_dist * (float(Settings.camera_scale) if has_node("/root/Settings") else 1.0)
	cam_arm.margin = 0.2
	cam_arm.collision_mask = 1
	cam_arm.add_excluded_object(get_rid())
	var sph := SphereShape3D.new()
	sph.radius = 0.24
	cam_arm.shape = sph
	cam_arm.rotation.x = -cam_pitch
	camera_rig.add_child(cam_arm)
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.near = 0.24
	cam.far = 190.0
	cam.current = true
	cam_arm.add_child(cam)
	_update_camera(0.0)


func _update_camera(_delta: float) -> void:
	if camera_rig == null:
		return
	var target_pos: Vector3 = global_position + Vector3(0, 1.55 + 0.12 * model_scale, 0)
	camera_rig.global_position = target_pos
	camera_rig.rotation.y = cam_yaw
	cam_arm.rotation.x = -cam_pitch
	cam_arm.spring_length = cam_dist * (float(Settings.camera_scale) if has_node("/root/Settings") else 1.0)


func _active_joypad() -> int:
	for id in Input.get_connected_joypads():
		return int(id)
	return -1


func _unhandled_input(event: InputEvent) -> void:
	if dead or battle == null or not battle.allow_player_camera():
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= event.relative.x * 0.0031
		cam_pitch = clampf(cam_pitch + event.relative.y * 0.0024, 0.06, 0.62)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = clampf(cam_dist - 0.5, 3.6, 7.4)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = clampf(cam_dist + 0.5, 3.6, 7.4)


func _on_stats_changed() -> void:
	if dead or battle == null:
		return
	var old_max: float = max_hp
	stats = Game.get_stats()
	max_hp = float(stats.max_hp)
	if max_hp > old_max:
		hp += (max_hp - old_max)  # bonus max health arrives filled
	hp = clampf(hp, 1.0, max_hp)
	defense_reduction = float(stats.damage_reduction)
	snacks_left = min(snacks_left, int(stats.snacks))
	if model != null:
		model.set_weapon(str(stats.weapon_model))


# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	if dead or battle == null:
		return
	tick_timers(delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	input_swapped_t = maxf(0.0, input_swapped_t - delta)
	perfect_cd = maxf(0.0, perfect_cd - delta)
	empowered_t = maxf(0.0, empowered_t - delta)
	_whisper_feed_cd = maxf(0.0, _whisper_feed_cd - delta)
	_whirl_cd = maxf(0.0, _whirl_cd - delta)
	if whirl_pending > 0.0:
		whirl_pending -= delta
		if whirl_pending <= 0.0:
			_do_whirl_spin()
	if hp < _last_hp - 0.001:
		damage_taken += _last_hp - hp
	_last_hp = hp
	_mash_t = maxf(0.0, _mash_t - delta)
	if _mash_t <= 0.0:
		_mash_count = 0
	# landing weight: dust, thud and a small camera punch
	if is_on_floor() and not _was_on_floor and _fall_v < -6.0:
		Fx.burst(battle, global_position + Vector3(0, 0.08, 0), Color(0.9, 0.86, 0.76), 6, 1.4, 0.2, "fx_glow", 0.26)
		Fx.ring(battle, global_position + Vector3(0, 0.06, 0), 1.1, Color(0.95, 0.9, 0.75), 0.2, 0.22)
		battle.add_shake(minf(0.22, absf(_fall_v) * 0.014))
		Audio.sfx("slam", 0.55, -13.0)
	_was_on_floor = is_on_floor()
	if not is_on_floor():
		_fall_v = minf(_fall_v, velocity.y)
	else:
		_fall_v = 0.0
	heal_cd = maxf(0.0, heal_cd - delta)
	combo_window_t = maxf(0.0, combo_window_t - delta)
	atk_buffer_t = maxf(0.0, atk_buffer_t - delta)
	_ai_heavy_cd = maxf(0.0, _ai_heavy_cd - delta)
	_ai_dash_cd = maxf(0.0, _ai_dash_cd - delta)
	if combo_window_t <= 0.0 and atk_state == Atk.NONE:
		combo_next = 0

	# HYPE slowly regenerates; hits and kills refill it much faster.
	if atk_state != Atk.SPECIAL:
		hype = minf(float(stats.hype_max), hype + float(stats.hype_regen) * 0.55 * delta)

	# gamepad camera: remappable axes from Settings (cam_x / cam_y)
	if not autoplay:
		var joy_id: int = _active_joypad()
		if joy_id >= 0:
			var jx: float = 0.0
			var jy: float = 0.0
			if has_node("/root/Settings"):
				jx = Settings.axis_value("cam_x")
				jy = Settings.axis_value("cam_y")
			else:
				jx = Input.get_joy_axis(joy_id, JOY_AXIS_RIGHT_X)
				jy = Input.get_joy_axis(joy_id, JOY_AXIS_RIGHT_Y)
			if absf(jx) > 0.18:
				cam_yaw -= jx * 2.7 * delta
			if absf(jy) > 0.18:
				cam_pitch = clampf(cam_pitch + jy * 1.7 * delta, 0.06, 0.62)

	# ---- gather inputs
	var move_dir := Vector3.ZERO
	var in_light := false
	var in_heavy := false
	var in_special := false
	var in_dash := false
	var in_heal := false
	var in_interact := false
	var in_jump := false
	var in_sprint := false
	var in_heelys := false
	if autoplay:
		_ai_think(delta)
		move_dir = _ai_move
		in_light = _ai_light
		in_heavy = _ai_heavy
		in_special = _ai_special
		in_dash = _ai_dash
		in_heal = _ai_heal
		in_interact = _ai_interact
	else:
		var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if has_node("/root/Settings"):
			iv += Settings.move_vector()
			if iv.length() > 1.0:
				iv = iv.normalized()
		if iv.length() > 0.08:
			move_dir = Vector3(iv.x, 0, iv.y).rotated(Vector3.UP, cam_yaw)
			if move_dir.length() > 1.0:
				move_dir = move_dir.normalized()
		in_light = Input.is_action_just_pressed("attack")
		in_heavy = Input.is_action_just_pressed("heavy_attack")
		in_special = Input.is_action_just_pressed("special_attack")
		in_dash = Input.is_action_just_pressed("dash")
		in_heal = Input.is_action_just_pressed("heal")
		in_interact = Input.is_action_just_pressed("interact")
		in_jump = InputMap.has_action("jump") and Input.is_action_just_pressed("jump")
		in_sprint = InputMap.has_action("sprint") and Input.is_action_pressed("sprint")
		in_heelys = InputMap.has_action("heelys") and Input.is_action_just_pressed("heelys")

	if input_swapped_t > 0.0:
		var tmp_swap: bool = in_light
		in_light = in_heavy
		in_heavy = tmp_swap
	if in_light:
		atk_buffer_t = 0.24
		atk_queued = "light"
	if in_heavy:
		atk_buffer_t = 0.26
		atk_queued = "heavy"
	if in_interact:
		battle.try_collect_nearest(self)
	if in_heal:
		_try_snack()

	# ---- platforming: jump, double jump, wall jump, ledge mantle, sprint, heelys
	jump_buffer_t = maxf(0.0, jump_buffer_t - delta)
	wall_jump_cd = maxf(0.0, wall_jump_cd - delta)
	mantle_cd = maxf(0.0, mantle_cd - delta)
	if in_heelys:
		heelys_on = not heelys_on
		if model != null:
			model.set_heelys(heelys_on)
		if battle != null and battle.hud != null:
			battle.hud.quick_feed("HEELYS %s" % ("ON — lean into it!" if heelys_on else "OFF"), Color(0.65, 0.92, 1.0))
		Audio.sfx("ui_confirm" if heelys_on else "ui_back", 1.1 if heelys_on else 0.9, -7.0)
	if air_slam_active:
		if is_on_floor():
			_execute_air_slam()
		else:
			velocity.y = -16.0
	if in_heavy and not is_on_floor() and atk_state == Atk.NONE and not air_slam_active and stun_t <= 0.0:
		_start_air_slam()
		in_heavy = false
	if in_jump and (battle == null or str(battle.get("modifier")) != "heelys_only"):
		jump_buffer_t = 0.15
	if battle != null and str(battle.get("modifier")) == "heelys_only":
		heelys_on = true
	if is_on_floor():
		coyote_t = 0.12
		jumps_left = 1
		air_dash_available = true
	else:
		coyote_t = maxf(0.0, coyote_t - delta)
	if jump_buffer_t > 0.0 and stun_t <= 0.0 and atk_state != Atk.SPECIAL:
		if not is_on_floor() and is_on_wall() and wall_jump_cd <= 0.0:
			var wn: Vector3 = get_wall_normal()
			wn.y = 0.0
			if wn.length() > 0.1:
				wn = wn.normalized()
				velocity.x = wn.x * 8.5
				velocity.z = wn.z * 8.5
				velocity.y = 8.8
				rotation.y = atan2(-wn.x, -wn.z)
				cam_yaw = rotation.y
			else:
				velocity.y = 9.6
			jumps_left = 1
			air_dash_available = true
			wall_jump_cd = 0.18
			jump_buffer_t = 0.0
			Fx.ring(battle, global_position + Vector3(0, 0.9, 0), 1.1, Color(0.8, 0.95, 1.0), 0.22, 0.22)
			Audio.sfx("dash", 1.15, -5.0)
		elif is_on_floor() or coyote_t > 0.0:
			velocity.y = 10.8 if heelys_on else 10.4
			coyote_t = 0.0
			jump_buffer_t = 0.0
			Fx.burst(battle, global_position + Vector3(0, 0.05, 0), Color(0.9, 0.88, 0.78), 3, 0.8, 0.2, "fx_glow", 0.24)
			Audio.sfx("swing_light", 1.3, -10.0)
		elif jumps_left > 0:
			jumps_left -= 1
			velocity.y = 8.8
			jump_buffer_t = 0.0
			Fx.ring(battle, global_position + Vector3(0, 0.35, 0), 0.95, Color(0.65, 0.9, 1.0), 0.2, 0.25)
			Audio.sfx("ui_confirm", 1.35, -9.0)
	# ledge mantle: airborne + moving into a low enough ledge (desks, tables, lockers)
	if not is_on_floor() and mantle_cd <= 0.0 and stun_t <= 0.0 and atk_state != Atk.SPECIAL:
		var mv_h: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
		if mv_h.length() > 0.6:
			var fwd: Vector3 = mv_h.normalized()
			var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
			var from: Vector3 = global_position + Vector3(0, 1.15, 0)
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + fwd * 0.85, 1)
			q.exclude = [get_rid()]
			var h1: Dictionary = space.intersect_ray(q)
			if not h1.is_empty():
				var tp_from: Vector3 = Vector3(h1.position.x, global_position.y + 1.75, h1.position.z) + fwd * 0.35
				var q2: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(tp_from, tp_from + Vector3(0, -1.15, 0), 1)
				q2.exclude = [get_rid()]
				var h2: Dictionary = space.intersect_ray(q2)
				if not h2.is_empty() and h2.normal.y > 0.55:
					var top_y: float = h2.position.y
					if top_y > global_position.y + 0.45 and top_y <= global_position.y + 2.05:
						global_position = Vector3(h2.position.x, top_y + 0.08, h2.position.z)
						var carry: float = maxf(Vector2(mv_h.x, mv_h.z).length() * 0.8, 3.5)
						velocity = Vector3(fwd.x * carry, 0.0, fwd.z * carry)
						mantle_cd = 0.35
						jumps_left = 1
						air_dash_available = true
						Fx.burst(battle, global_position + Vector3(0, 0.4, 0), Color(0.95, 0.9, 0.7), 2, 0.8, 0.15, "fx_glow", 0.25)
						Audio.sfx("swing_light", 0.9, -10.0)

	# ---- dash (cancels light/heavy, not the special)
	if dash_t > 0.0:
		dash_t -= delta
		move_actor(delta, dash_dir * 17.5, 90.0)
		set_facing_dir(dash_dir, delta, 25.0)
		model.set_locomotion(1.2)
		if heelys_on:
			_heelys_tackle_hits()
		dash_fx_t -= delta
		if dash_fx_t <= 0.0:
			dash_fx_t = 0.05
			Fx.burst(battle, global_position + Vector3(0, 0.9, 0), Color(0.6, 0.95, 1.0), 1, 0.6, 0.5, "fx_glow", 0.22)
		_update_camera(delta)
		return
	if in_dash and dash_cd <= 0.0 and atk_state != Atk.SPECIAL:
		if is_on_floor() or air_dash_available:
			if not is_on_floor():
				air_dash_available = false
			_start_dash(move_dir)
			_update_camera(delta)
			return
	if in_special and atk_state != Atk.SPECIAL:
		if hype + 0.01 >= float(stats.special_cost):
			_start_special()
		else:
			if battle.hud != null:
				battle.hud.deny_hype()
			Audio.sfx("ui_back", 1.0, -6.0)

	# ---- attack state machine
	match atk_state:
		Atk.NONE:
			if atk_buffer_t > 0.0:
				if atk_queued == "heavy":
					_start_heavy()
				elif atk_queued == "light":
					_start_light()
		Atk.LIGHT, Atk.HEAVY:
			atk_t += delta
			# soft auto-aim during the swing
			var aim := _nearest_enemy(4.2, true)
			if aim != null and atk_t < atk_hit_time:
				face_point(aim.global_position, delta, 10.0)
			if not atk_hit_done and atk_t >= atk_hit_time:
				_execute_melee_hit()
			if atk_t >= atk_dur:
				atk_state = Atk.NONE
				if atk_buffer_t > 0.0:
					if atk_queued == "heavy":
						_start_heavy()
					elif atk_queued == "light":
						_start_light()
		Atk.SPECIAL:
			atk_t += delta
			if atk_pulses_done < SPECIAL_PULSE_TIMES.size() and atk_t >= float(SPECIAL_PULSE_TIMES[atk_pulses_done]):
				_special_pulse()
				atk_pulses_done += 1
			if atk_t >= atk_dur:
				atk_state = Atk.NONE
				model.set_spin(false)

	# ---- locomotion
	var speed: float = float(stats.move_speed)
	var speed_mult: float = 1.0
	sprinting = in_sprint and is_on_floor() and atk_state == Atk.NONE and stun_t <= 0.0 and move_dir.length() > 0.1
	if atk_state == Atk.LIGHT:
		speed_mult = 0.34
	elif atk_state == Atk.HEAVY:
		speed_mult = 0.0
	elif atk_state == Atk.SPECIAL:
		speed_mult = 0.56
	elif sprinting:
		speed_mult = 1.34
	var desired := Vector3.ZERO
	if stun_t > 0.0:
		desired = Vector3.ZERO
	else:
		if heelys_on and is_on_floor() and atk_state == Atk.NONE:
			# Heelys = wheels on rails with steering agency: velocity is pinned to the wheel
			# heading (high lateral grip), speed is a scalar along that heading; steering
			# turns the heading and the skates carve after it instead of skating on ice.
			_heelys_move(delta, move_dir, speed)
		else:
			desired = move_dir * speed * speed_mult
			if atk_state == Atk.NONE and move_dir.length() > 0.05:
				set_facing_dir(move_dir, delta, 15.0)
			var acc_x: float = 30.0
			if move_dir.length() < 0.05:
				acc_x = 44.0
			if not is_on_floor():
				acc_x = 16.0
			if heelys_on:
				acc_x = 9.0
			move_actor(delta, desired, acc_x)
	var actual_speed: float = Vector2(velocity.x, velocity.z).length()
	model.set_locomotion(clampf(actual_speed / 5.8, 0.0, 1.4))
	_update_camera(delta)
	if autoplay and not dead:
		# keep the camera trailing behind the player for readable demo footage
		cam_yaw = lerp_angle(cam_yaw, rotation.y, clampf(delta * 2.2, 0.0, 1.0))


func _heelys_move(delta: float, move_dir: Vector3, speed: float) -> void:
	var cur: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var fwd: Vector3 = forward()
	var along: float = cur.dot(fwd)          # signed speed along the skates
	var lat: Vector3 = cur - fwd * along     # sideways slip (the "ice")
	var max_v: float = speed * 1.42
	if move_dir.length() > 0.05:
		# steer the skates toward the stick; faster/cleaner than a free-accel walker
		set_facing_dir(move_dir, delta, 13.5)
		fwd = forward()
		var push: float = clampf(move_dir.normalized().dot(fwd), -0.6, 1.0)
		if push < -0.25:
			# opposing input brakes hard and pushes back (no endless slide-through)
			along = move_toward(along, 0.0, 34.0 * delta)
			if along <= 0.5:
				along = move_toward(along, max_v * push, 15.0 * delta)
		else:
			var target: float = max_v * maxf(0.4, push)
			# push-off snappy from low speed, gentle when already rolling
			along = move_toward(along, target, (24.0 if absf(along) < 4.0 else 10.0) * delta)
		# wheels grip: kill sideways velocity quickly but allow a tiny carve
		lat = lat.move_toward(Vector3.ZERO, (28.0 + lat.length() * 5.0) * delta)
	else:
		# coasting: heels roll a little (not forever) and keep tracking straight
		along = move_toward(along, 0.0, 2.2 * delta)
		lat = lat.move_toward(Vector3.ZERO, 34.0 * delta)
	along = clampf(along, -max_v, max_v)
	kb_vel = kb_vel.move_toward(Vector3.ZERO, (14.0 + kb_vel.length() * 2.2) * delta)
	var hv: Vector3 = fwd * along + lat
	velocity.x = hv.x + kb_vel.x
	velocity.z = hv.z + kb_vel.z
	if is_on_floor() and velocity.y <= 0.0:
		velocity.y = -0.5
	elif not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()


func take_damage(amount: float, from_pos: Vector3, knock_force: float = 0.0, opts: Dictionary = {}) -> float:
	# War finale survival: with 100+ crowd units on the field, incoming chip damage is
	# scaled so the New Kid can actually contest rings instead of evaporating in 40 s.
	if battle != null and bool(battle.war_mode):
		amount *= 0.62
	return super.take_damage(amount, from_pos, knock_force, opts)


func _check_perfect_dodge() -> void:
	if perfect_cd > 0.0 or battle == null:
		return
	var threat: bool = false
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		if e.global_position.distance_to(global_position) > 5.2:
			continue
		var st: String = str(e.get("state"))
		if st == "windup" or st == "charging" or st == "ability" or st == "slam" or st == "attack":
			threat = true
			break
	if not threat:
		for pr in get_tree().get_nodes_in_group("projectiles"):
			if is_instance_valid(pr) and str(pr.get("team")) == "enemy" and pr.global_position.distance_to(global_position) < 4.2:
				threat = true
				break
	if not threat:
		return
	perfect_cd = 0.95
	empowered_t = 1.9
	_mash_count = 0
	hype = minf(float(stats.hype_max), hype + 14.0)
	Fx.ring(battle, global_position + Vector3(0, 1.0, 0), 1.6, Color(0.7, 0.95, 1.0), 0.22, 0.28)
	Audio.sfx("ui_confirm", 1.35, -4.0)
	if battle.hud != null:
		battle.hud.quick_feed("PERFECT DODGE  //  next hit +45%  +14 HYPE", Color(0.7, 0.95, 1.0))
	if str(stats.get("weapon_trait", "none")) == "counter":
		var counter_hits: int = 0
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and not e.dead and e.global_position.distance_to(global_position) <= 4.2:
				counter_hits += _hit_enemy(e, 1.25, 1.8, true, 0.34, 0.45)
		if counter_hits > 0:
			Fx.ring(battle, global_position + Vector3(0, 1.0, 0), 4.2, Color(0.78, 0.95, 1.0), 0.34, 0.3)
			Audio.sfx("crit", 0.95, -3.0)
			if battle.hud != null:
				battle.hud.quick_feed("COUNTER SHOCKWAVE!", Color(0.78, 0.95, 1.0))


func _start_air_slam() -> void:
	air_slam_active = true
	velocity.y = -16.0
	model.play_attack(3, 0.4)
	Fx.ring(battle, global_position + Vector3(0, 0.15, 0), 1.3, Color(0.95, 0.85, 0.55), 0.24, 0.25)
	Audio.sfx("swing_heavy", 1.05, -4.0)


func _execute_air_slam() -> void:
	air_slam_active = false
	var wtrait: String = str(stats.get("weapon_trait", "none"))
	var mult: float = 1.90 if wtrait == "slammer" else 1.65
	var radius: float = 3.9 if wtrait == "slammer" else 3.2
	var dmg: float = float(stats.weapon_damage) * mult
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var dxz: float = Vector2(e.global_position.x - global_position.x, e.global_position.z - global_position.z).length()
		if dxz <= radius and absf(e.global_position.y - global_position.y) <= 2.6:
			e.take_damage(dmg, global_position, 8.0, {"stun": 0.45, "knock_scale": 1.15})
			Fx.hit(battle, e.chest_pos(), Color(1.0, 0.82, 0.45), true)
	Fx.ring(battle, global_position + Vector3(0, 0.12, 0), radius, Color(1.0, 0.86, 0.5), 0.4, 0.3)
	Fx.burst(battle, global_position + Vector3(0, 0.2, 0), Color(0.95, 0.9, 0.75), 10, 1.8, 0.25, "fx_glow", 0.32)
	battle.add_shake(0.42)
	battle.request_hitstop(0.1)
	Audio.sfx("slam", 0.95, -1.0)
	hype = minf(float(stats.hype_max), hype + 12.0)
	model.cancel_attack()
	model.play_attack(3, 0.22)


func _heelys_tackle_hits() -> void:
	var dmg: float = float(stats.weapon_damage) * 0.75
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var id: int = e.get_instance_id()
		if _tackle_hits.has(id):
			continue
		var dxz: float = Vector2(e.global_position.x - global_position.x, e.global_position.z - global_position.z).length()
		if dxz <= 1.6 and absf(e.global_position.y - global_position.y) <= 2.2:
			_tackle_hits[id] = true
			e.take_damage(dmg, global_position, 6.5, {"stun": 0.3})
			Fx.hit(battle, e.chest_pos(), Color(0.65, 0.95, 1.0), false)
			Audio.sfx("hit_light", 1.15, -6.0)


func _start_dash(move_dir: Vector3) -> void:
	_tackle_hits.clear()
	_check_perfect_dodge()
	dash_dir = move_dir.normalized() if move_dir.length() > 0.1 else forward()
	dash_t = 0.19
	dash_cd = 0.78
	dash_fx_t = 0.0
	invuln_t = maxf(invuln_t, 0.3)
	if atk_state == Atk.LIGHT or atk_state == Atk.HEAVY:
		atk_state = Atk.NONE
		model.cancel_attack()
	model.set_locomotion(1.2)
	Audio.sfx("dash", 1.0, -2.0)
	Fx.ring(battle, global_position, 1.4, Color(0.55, 0.95, 1.0), 0.25, 0.3)


func _try_snack() -> void:
	if heal_cd > 0.0:
		return
	if hp >= max_hp - 0.5:
		if battle.hud != null:
			battle.hud.game_message("ALREADY AT FULL HEALTH")
		return
	if snacks_left <= 0:
		Audio.sfx("ui_back", 1.0, -4.0)
		if battle.hud != null:
			battle.hud.game_message("OUT OF SNACKS!  (Cafeteria gives +1 per battle)")
		return
	var amount: float = minf(max_hp - hp, max_hp * 0.35)
	snacks_left -= 1
	heal_cd = 1.0
	hp += amount
	Fx.heal(battle, global_position)
	Fx.damage_number(battle, head_pos() + Vector3(0, 0.25, 0), "+%d" % int(round(amount)), Color(0.55, 1.0, 0.6), true)
	Audio.sfx("heal", 1.0, -2.0)


# ------------------------------------------------------------------ attacks
func _start_light() -> void:
	if combo_window_t <= 0.0:
		combo_next = 0
	var idx: int = combo_next
	combo_next = (combo_next + 1) % 3
	combo_window_t = 0.95
	atk_state = Atk.LIGHT
	atk_style = idx
	atk_t = 0.0
	atk_hit_done = false
	atk_queued = ""
	atk_buffer_t = 0.0
	var rate: float = maxf(0.55, float(stats.attack_rate))
	atk_dur = maxf(0.15, float(LIGHT_DUR[idx]) / rate)
	atk_hit_time = atk_dur * (0.41 if idx < 2 else 0.45)
	_snap_to_target(4.8)
	model.cancel_attack()
	model.set_spin(false)
	model.play_attack(idx, atk_dur, _weapon_class())
	Audio.sfx("swing_light", 1.0 + idx * 0.06, -5.0)


func _start_heavy() -> void:
	atk_state = Atk.HEAVY
	atk_style = 3
	atk_t = 0.0
	atk_hit_done = false
	atk_queued = ""
	atk_buffer_t = 0.0
	var rate: float = maxf(0.55, float(stats.attack_rate))
	atk_dur = maxf(0.36, 0.64 / rate)
	atk_hit_time = atk_dur * 0.53
	_snap_to_target(4.0)
	model.cancel_attack()
	model.set_spin(false)
	model.play_attack(3, atk_dur, _weapon_class())
	Audio.sfx("swing_heavy", 1.0, -3.0)
	battle.add_shake(0.1)


func _start_special() -> void:
	var cost: float = float(stats.special_cost)
	hype = maxf(0.0, hype - cost)
	atk_state = Atk.SPECIAL
	atk_t = 0.0
	atk_dur = SPECIAL_DUR
	atk_pulses_done = 0
	atk_queued = ""
	atk_buffer_t = 0.0
	model.cancel_attack()
	model.set_spin(true)
	Audio.sfx("special", 1.0, 0.0)
	battle.add_shake(0.4)
	if battle.hud != null:
		battle.hud.flash_gold()
	Fx.ring(battle, global_position, SPECIAL_RADIUS, Color(1.0, 0.82, 0.35), 0.5, 0.2)


func _snap_to_target(max_dist: float) -> void:
	if autoplay:
		return
	var t := _nearest_enemy(max_dist, true)
	if t == null:
		return
	var to: Vector3 = t.global_position - global_position
	to.y = 0
	if to.length() > 0.05:
		rotation.y = atan2(-to.x, -to.z)
		facing_yaw = rotation.y


func _nearest_enemy(max_dist: float = 999.0, prefer_front: bool = false) -> Node3D:
	if battle == null:
		return null
	var best: Node3D = null
	var best_score: float = INF
	var f: Vector3 = forward()
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		var d: float = to.length()
		if d > max_dist:
			continue
		var score: float = d
		if prefer_front and d > 0.1:
			var ang: float = f.angle_to(to.normalized())
			if ang > deg_to_rad(115.0):
				score += 2.5
			score += ang * 0.8
		if e.get("is_leader"):
			score -= 0.6
		if score < best_score:
			best_score = score
			best = e
	return best


func _weapon_class() -> String:
	var wm: String = str(stats.get("weapon_model", ""))
	if wm in ["lunch_tray", "encyclopedia", "extinguisher"]:
		return "heavy"
	if wm in ["broom", "plunger", "mop"]:
		return "long"
	if wm in ["spork", "ruler", "stapler", "hallpass", "meterstick"]:
		return "fast"
	if wm in ["dodgeball"]:
		return "thrown"
	return "balanced"


func _register_ender(label: String, col: Color) -> void:
	last_ender = label
	var wc: String = _weapon_class()
	ender_counts[wc] = int(ender_counts.get(wc, 0)) + 1
	if battle != null:
		Fx.text_popup(battle, global_position + Vector3(0, 2.2, 0), label, col, 0.0042, 0.85, 0.3)


func _spawn_player_ball(target_pos: Vector3, dmg: float, splash: float = 0.0, gravity: float = 0.0, bounces: int = 0) -> void:
	if battle == null:
		return
	var from: Vector3 = chest_pos() + forward() * 0.45
	var lp := DodgeballProjectile.new()
	battle.add_child(lp)
	if gravity > 0.0:
		lp.setup(battle, from, target_pos, 1.0, dmg, 2.8, "player", 0, gravity, splash, splash * 0.9)
		var ft: float = 0.85
		var hv: Vector3 = Vector3(target_pos.x - from.x, 0.0, target_pos.z - from.z) / ft
		lp.vel = Vector3(hv.x, 0.5 * gravity * ft + 1.5, hv.z)
	else:
		lp.setup(battle, from, target_pos, 26.0, dmg, 1.5, "player", bounces, 0.0, splash, splash * 0.9)
	Audio.sfx("throw", 1.05, -4.0)


func _toss_ender(reach: float, emp: float) -> void:
	var targets: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		if e.global_position.distance_to(global_position) > 19.0:
			continue
		targets.append(e)
	targets.sort_custom(func(a, b): return a.global_position.distance_to(global_position) < b.global_position.distance_to(global_position))
	var dmg: float = float(stats.weapon_damage) * 1.05 * emp
	if targets.is_empty():
		for k in range(3):
			var ang: float = (-20.0 + k * 20.0) * PI / 180.0
			var dir: Vector3 = forward().rotated(Vector3.UP, ang)
			_spawn_player_ball(global_position + dir * 9.0 + Vector3(0, 1.2, 0), dmg, 0.0, 0.0, 1)
	else:
		for k in range(3):
			var t = targets[k % targets.size()]
			var tp: Vector3 = t.chest_pos() + Vector3(randf_range(-0.5, 0.5), 0.2, randf_range(-0.5, 0.5))
			_spawn_player_ball(tp, dmg, 0.0, 0.0, 1)
	Fx.ring(battle, global_position + forward() * 1.2, 1.4, Color(1.0, 0.85, 0.4), 0.26, 0.22)


func _toss_heavy(emp: float) -> void:
	var target_pos: Vector3 = global_position + forward() * 10.0 + Vector3(0, 0.2, 0)
	var best_d: float = 999.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var d: float = e.global_position.distance_to(global_position)
		if d < best_d and d < 20.0:
			best_d = d
			target_pos = Vector3(e.global_position.x, 0.2, e.global_position.z)
	var dmg: float = float(stats.weapon_damage) * 1.25 * emp
	_spawn_player_ball(target_pos, dmg, 2.4, 19.0, 0)
	var from: Vector3 = chest_pos() + forward() * 0.5
	Fx.ring(battle, Vector3(target_pos.x, 0.07, target_pos.z), 2.5, Color(1.0, 0.55, 0.28), 0.22, 0.35)
	Audio.sfx("throw", 0.85, -2.0)


func _execute_melee_hit() -> void:
	atk_hit_done = true
	var emp: float = 1.45 if empowered_t > 0.0 else 1.0
	if battle != null and str(battle.get("modifier")) == "swordless":
		emp *= 0.55
	var wtrait: String = str(stats.get("weapon_trait", "none"))
	var wclass: String = _weapon_class()
	if atk_state == Atk.LIGHT:
		var idx: int = atk_style
		var light_stun: float = 0.06 if idx < 2 else 0.22
		var mash_mult: float = 1.0
		if idx == 0:
			if _mash_t > 0.0:
				_mash_count += 1
			else:
				_mash_count = 1
			_mash_t = 2.2
			if _mash_count >= 4:
				mash_mult = 0.72
				light_stun = 0.0
				if _mash_count == 4 and battle.hud != null:
					battle.hud.quick_feed("STALE COMBO — mix in heavy / air slam / special!", Color(0.95, 0.78, 0.5))
		elif idx == 2:
			mash_mult = 1.08
		var l_reach: float = float(LIGHT_REACH_BONUS[idx])
		var l_arc: float = float(LIGHT_ARC_BONUS[idx])
		var l_knock: float = float(LIGHT_KNOCK[idx])
		var l_mult: float = float(LIGHT_MULT[idx]) * mash_mult * emp
		# ---- weapon-class light movesets; 3rd hit is a class ender ----
		match wclass:
			"long":
				l_reach += 0.35
				if idx == 2:
					l_reach += 1.15
					l_arc += 85.0
					l_knock *= 1.25
					l_mult *= 1.12
			"heavy":
				if idx == 2:
					l_knock *= 1.35
					l_mult *= 1.06
			"fast":
				l_mult *= 1.0 + 0.04 * idx
				if idx == 2:
					l_mult *= 1.12
			"thrown":
				if idx == 2:
					l_reach += 0.45
					l_arc += 30.0
					l_knock *= 1.15
		var hits: int = _melee_hit(float(stats.reach) + l_reach, float(stats.arc) + l_arc, l_mult, l_knock, false, light_stun)
		if idx == 2:
			match wclass:
				"heavy":
					# QUAKE SLAM: a second ground ring cracks outward, staggering and launching
					var eh: int = _melee_hit(float(stats.reach) + l_reach + 1.65, 360.0, 0.55 * emp, 2.55, true, 0.55)
					hits += eh
					Fx.ring(battle, global_position, float(stats.reach) + l_reach + 1.9, Color(1.0, 0.55, 0.2), 0.44, 0.22)
					Fx.burst(battle, global_position + Vector3(0, 0.2, 0), Color(0.95, 0.78, 0.5), 14, 4.5, 0.34, "fx_spark", 0.5)
					battle.add_shake(0.5)
					battle.request_hitstop(0.055)
					Audio.sfx("slam", 0.8, -3.0)
					_register_ender("QUAKE SLAM", Color(1.0, 0.62, 0.25))
				"long":
					# SWEEP LUNGE: ride the swing forward and drag a second wide arc behind it
					velocity += forward() * 6.2
					var eh2: int = _melee_hit(float(stats.reach) + l_reach + 0.35, 205.0, 0.36 * emp, 1.15, false, 0.24)
					hits += eh2
					Fx.slash(battle, global_position + forward() * 0.4, float(stats.reach) + l_reach + 1.0, Color(0.45, 0.95, 0.9), true)
					Audio.sfx("swing_heavy", 0.9, -4.0)
					_register_ender("SWEEP LUNGE", Color(0.45, 0.95, 0.9))
				"fast":
					# FLURRY ENDER: two extra blur hits in the same beat
					for k in range(2):
						var eh3: int = _melee_hit(float(stats.reach) + l_reach + 0.3, 190.0, 0.42 * emp, 0.85, false, 0.12)
						hits += eh3
					Fx.slash(battle, global_position, float(stats.reach) + 1.0, Color(0.55, 0.9, 1.0), false)
					Fx.slash(battle, global_position, float(stats.reach) + 1.1, Color(0.75, 0.95, 1.0), false)
					Audio.sfx("swing_light", 1.3, -3.0)
					_register_ender("FLURRY ENDER", Color(0.6, 0.92, 1.0))
				"thrown":
					# RICOCHET TOSS: 3 bouncing balls jump to the nearest targets
					_toss_ender(float(stats.reach) + l_reach, emp)
					_register_ender("RICOCHET TOSS", Color(1.0, 0.85, 0.42))
		if hits > 0:
			if empowered_t > 0.0:
				empowered_t = 0.0
				Fx.ring(battle, global_position + Vector3(0, 1.0, 0), 1.4, Color(0.7, 0.95, 1.0), 0.26, 0.25)
			if wtrait == "pogo" and not is_on_floor():
				velocity.y = 8.8
				jumps_left = maxi(jumps_left, 1)
				Fx.ring(battle, global_position + Vector3(0, 0.9, 0), 1.2, Color(0.7, 0.95, 1.0), 0.22, 0.18)
				Audio.sfx("ui_confirm", 1.1, -8.0)
				if battle.hud != null and _whisper_feed_cd <= 0.0:
					_whisper_feed_cd = 1.4
					battle.hud.quick_feed("POGO!", Color(0.72, 0.95, 1.0))
			Fx.slash(battle, global_position, float(stats.reach) + 0.3, Color(1.0, 0.86, 0.42) if idx < 2 else Color(1.0, 0.62, 0.25), idx == 2)
			if idx == 2:
				battle.add_shake(0.3)
				battle.request_hitstop(0.035)
	elif atk_state == Atk.HEAVY:
		if wclass == "thrown":
			# BOMB TOSS: arcing splash ball instead of a swing
			_toss_heavy(emp)
			_register_ender("BOMB TOSS", Color(1.0, 0.62, 0.3))
			battle.add_shake(0.35)
			battle.request_hitstop(0.045)
			_mash_count = 0
			return
		var hmult: float = HEAVY_MULT * (1.35 if wtrait == "slammer" else 1.0) * emp
		if _mash_count >= 2:
			hmult *= 1.25
		_mash_count = 0
		var hreach: float = 0.85 + (0.35 if wtrait == "slammer" else 0.0)
		var harc: float = 360.0
		var hstun: float = 0.45
		if wclass == "long":
			hmult *= 1.24
			hreach += 1.85
			harc = 68.0
			velocity += forward() * 8.2
		elif wclass == "heavy":
			hmult *= 1.15
			hreach += 0.25
		elif wclass == "fast":
			hmult *= 1.04
			hreach += 0.15
		if battle != null and bool(battle.get("bookworm_whisper_active")):
			hmult *= 0.6
			if _whisper_feed_cd <= 0.0 and battle.hud != null:
				_whisper_feed_cd = 1.6
				battle.hud.quick_feed("THE BOOKWORM: \"SHHH.\"  (heavy muffled — dance around the whisper)", Color(0.82, 0.88, 1.0))
		if wtrait == "whirl":
			whirl_pending = 0.17
		var hits2: int = _melee_hit(float(stats.reach) + hreach, harc, hmult, 2.35, true, hstun)
		if wclass == "long":
			Fx.ring(battle, global_position + forward() * 1.2, 1.3, Color(0.45, 0.95, 0.9), 0.3, 0.2)
			_register_ender("PIERCING LUNGE", Color(0.45, 0.95, 0.9))
		elif wclass == "fast":
			hits2 += _melee_hit(float(stats.reach) + hreach + 0.2, 360.0, hmult * 0.55, 1.4, true, 0.22)
			_register_ender("TWIN BLUR", Color(0.62, 0.92, 1.0))
		elif wclass == "heavy":
			# SEISMIC SLAM: bigger late shockwave after the impact
			hits2 += _melee_hit(float(stats.reach) + hreach + 1.15, 360.0, hmult * 0.36, 2.1, true, 0.5)
			_register_ender("SEISMIC SLAM", Color(1.0, 0.55, 0.22))
		Fx.slash(battle, global_position, float(stats.reach) + 1.1, Color(1.0, 0.55, 0.22), true)
		Fx.ring(battle, global_position, float(stats.reach) + 1.2, Color(1.0, 0.8, 0.4), 0.34, 0.25)
		battle.add_shake(0.62)
		Audio.sfx("swing_heavy", 0.85, -2.0)
		if hits2 > 0:
			if empowered_t > 0.0:
				empowered_t = 0.0
				Fx.ring(battle, global_position + Vector3(0, 1.0, 0), 1.6, Color(0.7, 0.95, 1.0), 0.3, 0.25)
			if wtrait == "pogo" and not is_on_floor():
				velocity.y = 9.0
				jumps_left = maxi(jumps_left, 1)
			battle.request_hitstop(0.09)


func _do_whirl_spin() -> void:
	if _whirl_cd > 0.0 or battle == null:
		return
	_whirl_cd = 0.35
	var hits: int = _melee_hit(float(stats.reach) + 1.4, 360.0, 1.15, 1.6, true, 0.32)
	Fx.slash(battle, global_position, float(stats.reach) + 1.5, Color(0.72, 0.95, 1.0), true)
	Fx.ring(battle, global_position, float(stats.reach) + 1.6, Color(0.72, 0.95, 1.0), 0.3, 0.22)
	if hits > 0:
		battle.request_hitstop(0.045)
		battle.add_shake(0.25)
	Audio.sfx("swing_heavy", 0.7, -6.0)


func _melee_hit(reach: float, arc_deg: float, mult: float, knock_mult: float, heavy: bool, stun_amt: float = 0.06) -> int:
	var hits: int = 0
	var origin: Vector3 = global_position
	var f: Vector3 = forward()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var from: Vector3 = chest_pos()
	var enemies: Array = get_tree().get_nodes_in_group("enemies").duplicate()
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var to: Vector3 = e.global_position - origin
		to.y = 0.0
		var d: float = to.length()
		if d > reach + float(e.radius) + 0.1:
			continue
		if arc_deg < 350.0 and d > 0.25:
			var ang: float = rad_to_deg(f.angle_to(to.normalized()))
			if ang > arc_deg * 0.5 + 6.0:
				continue
		if space != null and not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, e.chest_pos(), 1)).is_empty():
			continue  # walls block melee
		hits += _hit_enemy(e, mult, knock_mult, heavy, stun_amt, 0.35 if heavy else 0.0)
	return hits


func _special_pulse() -> void:
	var hits: int = 0
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var from: Vector3 = chest_pos()
	var enemies: Array = get_tree().get_nodes_in_group("enemies").duplicate()
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		if to.length() > SPECIAL_RADIUS + float(e.radius):
			continue
		if space != null and not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, e.chest_pos(), 1)).is_empty():
			continue
		hits += _hit_enemy(e, SPECIAL_PULSE_MULT * float(stats.special_power), 1.15, true, 0.26, 0.35, true)
	_mash_count = 0
	if hits > 0:
		battle.request_hitstop(0.035)
		battle.add_shake(0.18)
	Fx.ring(battle, global_position, SPECIAL_RADIUS, Color(1.0, 0.82, 0.35), 0.42, 0.3)
	Fx.ring(battle, global_position, SPECIAL_RADIUS * 0.72, Color(0.65, 0.95, 1.0), 0.36, 0.35)
	battle.add_shake(0.36)
	Audio.sfx("hit_heavy", 0.92, -2.0)
	if hits > 0:
		battle.request_hitstop(0.03)


## Returns 1 if the hit landed (for combo counters), else 0.
func _hit_enemy(e, mult: float, knock_mult: float, big: bool, stun: float, guard_break_extra: float, from_special: bool = false) -> int:
	var crit: bool = randf() < float(stats.crit)
	var wtrait: String = str(stats.get("weapon_trait", "none"))
	var raw: float = float(stats.weapon_damage) * mult * randf_range(0.94, 1.06)
	if crit:
		raw *= float(stats.crit_mult)
	if wtrait == "precision" and crit:
		raw *= 1.15
	if wtrait == "steady" and e.hp >= e.max_hp * 0.70:
		raw *= 1.12
	if wtrait == "boss_bane" and (bool(e.get("is_leader")) or str(e.get("role")) == "elite"):
		raw *= 1.18
	var knock: float = float(stats.knock) * knock_mult * (1.25 if crit else 1.0)
	var was_alive: bool = not e.dead
	var opts := {"crit": crit, "stun": stun, "guard_break": float(stats.guard_break) + guard_break_extra}
	var dealt: float = float(e.take_damage(raw, global_position, knock, opts))
	if dealt <= 0.0:
		return 0
	battle.damage_dealt += dealt
	var col: Color = Color(1.0, 0.85, 0.35)
	if crit:
		col = Color(1.0, 0.52, 0.2)
	elif not big:
		col = Color(1.0, 0.95, 0.82)
	var epos: Vector3 = e.global_position + Vector3(0, 1.55 + randf() * 0.35, 0)
	Fx.damage_number(battle, epos, int(round(dealt)), col, big, crit)
	Fx.hit(battle, e.chest_pos() + Vector3(0, 0.15, 0), Color(1.0, 0.9, 0.55) if not crit else Color(1.0, 0.6, 0.3), big, crit)
	Audio.sfx("crit" if crit else ("hit_heavy" if big else "hit_light"), randf_range(0.95, 1.08), -3.0 if not big else -1.0)
	var hg: float = 1.30 if wtrait == "hype" else (1.25 if wtrait == "rally" else 1.0)
	if was_alive and e.dead:
		Audio.sfx("enemy_down" if not e.get("is_leader") else "leader_down", randf_range(0.95, 1.05), -3.0)
		if not from_special:
			hype = minf(float(stats.hype_max), hype + 7.2 * float(stats.hype_gain) * hg)
	if not from_special:
		hype = minf(float(stats.hype_max), hype + 3.4 * float(stats.hype_gain) * hg)
	if dealt > 0.0 and not e.dead and e.has_method("apply_status"):
		match wtrait:
			"bleed":
				e.apply_status("bleed", 3.0, dealt * 0.12)
			"slow":
				e.apply_status("slow", 2.5, 0.30)
			"vuln":
				e.apply_status("vuln", 4.0, 0.20)
			"splash":
				var splash_dmg: float = raw * 0.22
				for o in get_tree().get_nodes_in_group("enemies"):
					if o == e or not is_instance_valid(o) or o.dead:
						continue
					if o.global_position.distance_to(e.global_position) <= 2.0:
						o.take_damage(splash_dmg, global_position, 1.5, {"stun": 0.04, "guard_break": 0.0})
	var ls: float = float(stats.lifesteal)
	if ls > 0.0 and not dead:
		hp = minf(max_hp, hp + dealt * ls)
	if big:
		battle.add_shake(0.16)
	battle.register_player_hit()
	return 1


func on_damaged(_dmg: float, _from_pos: Vector3, _opts: Dictionary) -> void:
	if battle == null:
		return
	battle.add_shake(0.3)
	if battle.hud != null:
		battle.hud.hurt_flash()
	Audio.sfx("hurt", 1.0, -3.0)


func on_death(from_pos: Vector3, opts: Dictionary) -> void:
	if dead:
		return
	model.set_spin(false)
	super.on_death(from_pos, opts)
	if battle != null:
		battle.on_player_died()


# ------------------------------------------------------------------ autopilot
func _ai_think(delta: float) -> void:
	_ai_light = false
	_ai_heavy = false
	_ai_special = false
	_ai_dash = false
	_ai_heal = false
	_ai_interact = false
	_ai_move = Vector3.ZERO
	_ai_t += delta
	_ai_strafe_t -= delta
	if _ai_strafe_t <= 0.0:
		_ai_strafe_t = randf_range(1.2, 2.6)
		_ai_strafe_sign = 1.0 if randf() < 0.5 else -1.0

	var target = _nearest_enemy(999.0, false)
	# War mode: autopilot focuses live enemy base captains so bases actually flip.
	if battle != null and bool(battle.war_mode):
		var best_cap = null
		var best_cd: float = 1e9
		for b in battle.war_bases:
			var cap = b.get("captain_node")
			if is_instance_valid(cap) and not cap.dead and str(b.owner) == "enemy" and not bool(b.is_hq):
				var cd: float = global_position.distance_to(cap.global_position)
				if cd < best_cd:
					best_cd = cd
					best_cap = cap
		if best_cap != null:
			target = best_cap
		elif bool(battle.hq_unlocked) and is_instance_valid(battle.leader_node) and not battle.leader_node.dead:
			target = battle.leader_node
	# danger avoidance from leader telegraphs
	var esc: Vector3 = battle.danger_escape_dir(global_position) if battle != null else Vector3.ZERO
	if esc.length() > 0.01:
		_ai_move = esc.normalized()
		if _ai_dash_cd <= 0.0 and dash_cd <= 0.0 and dash_t <= 0.0:
			_ai_dash = true
			_ai_dash_cd = 0.8
		return
	if target == null:
		# regroup near the arena centre / objective while waiting for the next wave
		var goal: Vector3 = battle.get_objective_point() if battle != null else global_position
		var to_goal: Vector3 = goal - global_position
		to_goal.y = 0
		if to_goal.length() > 2.5:
			_ai_move = to_goal.normalized()
		return

	var to_t: Vector3 = target.global_position - global_position
	to_t.y = 0.0
	var dist: float = to_t.length()
	var dir: Vector3 = to_t.normalized() if dist > 0.01 else forward()
	var reach: float = float(stats.reach) + 0.25
	var near_count: int = 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.dead and e.global_position.distance_to(global_position) <= SPECIAL_RADIUS - 0.4:
			near_count += 1
	var cost: float = float(stats.special_cost)
	var target_is_leader: bool = bool(target.get("is_leader"))
	var target_guarding: bool = str(target.get("role")) == "elite" and float(target.get("guard_broken_t")) <= 0.0

	# healing
	if heal_cd <= 0.0 and snacks_left > 0 and hp < max_hp * (0.58 if near_count < 3 else 0.72):
		_ai_heal = true

	# autopilot only: route through the two doorways of the classroom_wing layout
	var route: Vector3 = _ai_route_dir(target.global_position)
	if route.length() > 0.01:
		_ai_move = route
		return

	# dash out when badly swarmed
	if dash_cd <= 0.0 and dash_t <= 0.0 and hp < max_hp * 0.42 and near_count >= 2 and _ai_dash_cd <= 0.0:
		_ai_dash = true
		_ai_dash_cd = 1.2
		_ai_move = (-dir + dir.cross(Vector3.UP) * _ai_strafe_sign).normalized()

	# special when it will hit real value
	if hype + 0.01 >= cost and atk_state != Atk.SPECIAL:
		if near_count >= 2 or (near_count >= 1 and hype >= float(stats.hype_max) - 1.0):
			_ai_special = true

	# heavy attack to break clumps
	if dist <= reach + 0.5 and _ai_heavy_cd <= 0.0 and atk_state == Atk.NONE:
		if near_count >= 2 or target_is_leader or target_guarding:
			_ai_heavy = true
			_ai_heavy_cd = 2.6

	# keep swinging
	if dist <= reach + float(target.radius) + 0.35:
		_ai_light = true
		# orbit a little so the autopilot doesn't stand inside the boss
		if dist < 1.5 and target_is_leader:
			_ai_move = (-dir * 0.55 + dir.cross(Vector3.UP) * _ai_strafe_sign * 0.7).normalized()
		else:
			_ai_move = dir * 0.25
	else:
		# chase: lead slightly around obstacles (no navmesh, arenas are mostly open)
		_ai_move = dir
		if _ai_t > 1.8:
			_ai_t = 0.0
	# don't walk into heavy attacks while winding up unless we are mid-combo
	if atk_state != Atk.NONE and atk_state != Atk.LIGHT:
		_ai_move *= 0.1


# ------------------------------------------------------------------ autopilot routing (classroom_wing only)
func _ai_zone(z: float) -> int:
	if z > 3.0:
		return 0  # lobby / common room
	if z > -2.0:
		return 1  # hallway
	return 2      # classroom


## Several arenas are one open room, but classroom_wing has three zones split by walls with
## doorways (hall opening x[-2.4,2.4] at z=3; side doors x[-6.1,-4.5] / [4.5,6.1] at z=-2).
## The autopilot takes waypoints through those openings instead of beelining into a wall.
func _ai_route_dir(tpos: Vector3) -> Vector3:
	if battle == null:
		return Vector3.ZERO
	if str(battle.territory.get("layout", "")) != "classroom_wing":
		return Vector3.ZERO
	var p: Vector3 = global_position
	var pr: int = _ai_zone(p.z)
	var tr: int = _ai_zone(tpos.z)
	if pr == tr:
		return Vector3.ZERO
	var goal := Vector3.ZERO
	if pr == 0:
		if absf(p.x) > 1.6 or p.z < 3.9:
			goal = Vector3(0.0, 0.0, 4.5)
		else:
			goal = Vector3(0.0, 0.0, 2.0)
	elif pr == 1:
		if tr == 0:
			if absf(p.x) > 1.6 or p.z > 2.2:
				goal = Vector3(0.0, 0.0, 2.0)
			else:
				goal = Vector3(0.0, 0.0, 4.4)
		else:
			var door_x: float = -5.3 if p.x < 0.0 else 5.3
			if p.z > -1.2 or absf(p.x - door_x) > 0.7:
				goal = Vector3(door_x, 0.0, -0.9)
			else:
				goal = Vector3(door_x, 0.0, -3.2)
	else:
		var door_x2: float = -5.3 if p.x < 0.0 else 5.3
		if absf(p.x - door_x2) > 0.7 and p.z < -2.4:
			goal = Vector3(door_x2, 0.0, -3.2)
		elif tr == 1:
			goal = Vector3(door_x2, 0.0, -1.0)
		elif p.z < -1.6:
			goal = Vector3(door_x2, 0.0, -0.9)
		else:
			goal = Vector3(0.0, 0.0, 2.0)
	var d: Vector3 = goal - p
	d.y = 0.0
	if d.length() < 0.05:
		return Vector3.ZERO
	return d.normalized()
