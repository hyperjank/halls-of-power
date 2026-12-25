class_name CharacterModel
extends Node3D
## Procedurally assembled, procedurally animated low-poly character built from a
## Blender-generated GLB part kit.  No imported animation clips: poses are layered
## every frame (locomotion + attack + hit flinch + death) so combat timing always
## matches the gameplay code.  Rigid articulated parts are period-appropriate for
## late-PS1 character models.

const WEAPON_SCALE := {"meterstick": 0.86, "ruler": 0.86, "spork": 0.92, "dodgeball": 0.92, "encyclopedia": 0.82,
	"plunger": 0.82, "broom": 0.72, "extinguisher": 0.9, "hallpass": 0.92,
	"lunch_tray": 0.84, "tennis_racket": 0.82, "stapler": 0.86}

var model_name: String = "player"
var model_scale: float = 1.0
var mat: ShaderMaterial
var body: Node3D
var piv: Dictionary = {}
var weapon_mount: Node3D
var weapon_key: String = ""

var _locomotion: float = 0.0
var _move_phase: float = 0.0
var _anim_time: float = 0.0

var _attacking: bool = false
var _attack_class: String = "balanced"
var _attack_t: float = 0.0
var _attack_dur: float = 0.3
var _attack_style: int = 0  # 0,1,2 = light combo; 3 = heavy; 4 = special
var _spin: bool = false
var _spin_amount: float = 0.0
var _flinch_t: float = 0.0
var _dead: bool = false
var _dead_t: float = 0.0
var _dead_dir: float = 1.0
var _flash: float = 0.0
var _flash_t: float = 0.0
var _idle_offset: float = 0.0
var _heely_mode: bool = false
var _heely_wheels: Array = []

var _head_mat: Material
var _blob: MeshInstance3D


func setup(p_model: String, p_scale: float = 1.0, weapon: String = "") -> CharacterModel:
	model_name = p_model
	model_scale = p_scale
	weapon_key = weapon
	_idle_offset = randf() * TAU
	_build()
	return self


func _build() -> void:
	var kit: Dictionary = Assets.get_kit(model_name)
	mat = Assets.surface_mat("fabric").duplicate()
	# blob shadow lives at ground level outside the falling body
	var quad := QuadMesh.new()
	quad.size = Vector2(1.38, 1.0)
	_blob = MeshInstance3D.new()
	_blob.mesh = quad
	_blob.material_override = Assets.fx_material("fx_blob", false, false)
	_blob.rotation.x = -PI / 2
	_blob.position.y = 0.058
	_blob.scale = Vector3.ONE * model_scale
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blob)

	body = Node3D.new()
	body.name = "Body"
	body.scale = Vector3.ONE * model_scale
	add_child(body)

	var hips := _pivot("Hips", body, Vector3(0, 0.95, 0))
	_add(hips, kit.get("hips", null))
	piv["hips"] = hips

	var torso := _pivot("Torso", hips, Vector3(0, 0.06, 0))
	_add(torso, kit.get("torso", null))
	piv["torso"] = torso

	var head := _pivot("Head", torso, Vector3(0, 0.55, 0))
	_add(head, kit.get("head", null))
	piv["head"] = head

	# arms: right = +X (weapon hand), left = -X
	for side in ["l", "r"]:
		var sx := 1.0 if side == "r" else -1.0
		var sh := _pivot("Shoulder_" + side, torso, Vector3(0.232 * sx, 0.455, 0))
		_add(sh, kit.get("upper_arm", null))
		var el := _pivot("Elbow_" + side, sh, Vector3(0, -0.275, 0))
		_add(el, kit.get("lower_arm", null))
		var wr := _pivot("Wrist_" + side, el, Vector3(0, -0.262, 0))
		_add(wr, kit.get("hand", null))
		piv["shoulder_" + side] = sh
		piv["elbow_" + side] = el
		piv["wrist_" + side] = wr

	# The weapon lives on the body (not the wrist): its position tracks the right hand, but its
	# orientation is aimed forward/outward in body space so the blade never points back at the
	# character no matter how the arm chain is posed.
	weapon_mount = Node3D.new()
	weapon_mount.name = "WeaponMount"
	weapon_mount.position = Vector3(0.36, 1.30, -0.28)
	body.add_child(weapon_mount)

	for side in ["l", "r"]:
		var sx := 1.0 if side == "r" else -1.0
		var hipj := _pivot("Leg_" + side, hips, Vector3(0.105 * sx, -0.06, 0))
		_add(hipj, kit.get("upper_leg", null))
		var knee := _pivot("Knee_" + side, hipj, Vector3(0, -0.42, 0))
		_add(knee, kit.get("lower_leg", null))
		var ankle := _pivot("Foot_" + side, knee, Vector3(0, -0.40, 0))
		_add(ankle, kit.get("foot", null))
		piv["leg_" + side] = hipj
		piv["knee_" + side] = knee
		piv["foot_" + side] = ankle

	if weapon_key != "":
		_attach_weapon(weapon_key)
	_update_weapon_pose()


func _pivot(nm: String, parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = pos
	parent.add_child(n)
	return n


func _add(parent: Node3D, mesh) -> void:
	if mesh == null or not (mesh is Mesh):
		return
	var mi := Assets.make_mesh_instance(mesh, mat)
	parent.add_child(mi)


func _attach_weapon(key: String) -> void:
	for c in weapon_mount.get_children():
		c.queue_free()
	var w := Assets.spawn_weapon(key)
	Assets._override_materials(w, mat)
	var s: float = float(WEAPON_SCALE.get(key, 0.86))
	w.scale = Vector3.ONE * s
	weapon_mount.add_child(w)


func set_weapon(key: String) -> void:
	if key == weapon_key:
		return
	weapon_key = key
	_attach_weapon(key)


# ------------------------------------------------------------------ animation triggers
func set_heelys(on: bool) -> void:
	_heely_mode = on
	if _heely_wheels.is_empty() and piv.has("foot_l") and piv.has("foot_r"):
		var wmat := StandardMaterial3D.new()
		wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wmat.albedo_color = Color(0.35, 0.88, 1.0)
		for side in ["l", "r"]:
			var foot: Node3D = piv["foot_" + side]
			for zoff in [-0.02, 0.075]:
				var w := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.062
				cm.bottom_radius = 0.062
				cm.height = 0.052
				cm.radial_segments = 8
				cm.rings = 1
				w.mesh = cm
				w.material_override = wmat
				w.rotation.z = PI * 0.5
				w.position = Vector3(0.0, -0.075, zoff)
				foot.add_child(w)
				_heely_wheels.append(w)
	for w in _heely_wheels:
		if is_instance_valid(w):
			w.visible = on


func set_locomotion(amount: float) -> void:
	_locomotion = clampf(amount, 0.0, 1.5)


func play_attack(style: int, duration: float, weapon_class: String = "balanced") -> void:
	_attacking = true
	_attack_style = style
	_attack_class = weapon_class
	_attack_dur = maxf(0.08, duration)
	_attack_t = 0.0


func cancel_attack() -> void:
	_attacking = false


func is_attacking() -> bool:
	return _attacking


func set_spin(active: bool) -> void:
	_spin = active


func flinch() -> void:
	_flinch_t = 0.24


func flash(amount: float = 1.0, time: float = 0.09) -> void:
	_flash = amount
	_flash_t = time
	mat.set_shader_parameter("flash", amount)


func die(from_dir: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	_dead = true
	_dead_t = 0.0
	_attacking = false
	_spin = false
	_dead_dir = 1.0 if randf() < 0.5 else -1.0
	if from_dir.x < -0.1:
		_dead_dir = -1.0
	elif from_dir.x > 0.1:
		_dead_dir = 1.0


func is_dead() -> bool:
	return _dead


func revive() -> void:
	_dead = false
	_dead_t = 0.0
	_attacking = false
	_spin = false
	_spin_amount = 0.0
	_flash_t = 0.0
	mat.set_shader_parameter("flash", 0.0)
	body.rotation = Vector3.ZERO
	body.position = Vector3.ZERO


# ------------------------------------------------------------------ per-frame pose
func _process(delta: float) -> void:
	_anim_time += delta
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0 and not _dead:
			mat.set_shader_parameter("flash", 0.0)

	if not _dead and _heely_mode:
		for w in _heely_wheels:
			if is_instance_valid(w) and w.visible:
				w.rotate_object_local(Vector3.UP, -delta * (4.0 + _locomotion * 14.0))
	if _dead:
		_dead_t += delta
		var k: float = clampf(_dead_t / 0.38, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		body.rotation.x = lerpf(0.0, -1.42, k)
		body.rotation.z = lerpf(0.0, _dead_dir * 0.35, k)
		body.position.y = lerpf(0.0, -0.05, k)
		# slight bounce on landing
		if _dead_t > 0.38:
			body.position.y = -0.05 + sin(minf((_dead_t - 0.38) / 0.25, 1.0) * PI) * 0.02
		return

	if _spin:
		_spin_amount = move_toward(_spin_amount, 1.0, delta * 8.0)
		body.rotation.y += delta * 21.0
	else:
		_spin_amount = move_toward(_spin_amount, 0.0, delta * 6.0)
		# ease body back to facing forward when not spinning
		body.rotation.y = lerp_angle(body.rotation.y, 0.0, clampf(delta * 18.0, 0.0, 1.0))

	# locomotion phase
	var move_speed: float = _locomotion
	_move_phase += delta * lerpf(5.0, 12.5, clampf(move_speed, 0.0, 1.2)) * maxf(0.25, minf(move_speed, 1.2))
	if move_speed < 0.03:
		_move_phase = lerp(_move_phase, 0.0, clampf(delta * 8.0, 0.0, 1.0))

	# ---- reset to neutral pose
	var breathe: float = sin(_anim_time * 2.1 + _idle_offset)
	var hips: Node3D = piv["hips"]
	var torso: Node3D = piv["torso"]
	var head: Node3D = piv["head"]
	var sh_l: Node3D = piv["shoulder_l"]
	var sh_r: Node3D = piv["shoulder_r"]
	var el_l: Node3D = piv["elbow_l"]
	var el_r: Node3D = piv["elbow_r"]
	var wr_l: Node3D = piv["wrist_l"]
	var wr_r: Node3D = piv["wrist_r"]
	var leg_l: Node3D = piv["leg_l"]
	var leg_r: Node3D = piv["leg_r"]
	var knee_l: Node3D = piv["knee_l"]
	var knee_r: Node3D = piv["knee_r"]
	var foot_l: Node3D = piv["foot_l"]
	var foot_r: Node3D = piv["foot_r"]

	var run_w: float = clampf(move_speed, 0.0, 1.15)
	var sw: float = sin(_move_phase)
	var cw: float = cos(_move_phase)

	body.position.z = lerpf(body.position.z, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	hips.position.y = 0.95 + breathe * 0.006 - abs(sw) * 0.025 * run_w
	hips.rotation = Vector3(0.0, sw * 0.085 * run_w, 0.0)

	torso.rotation = Vector3(0.05 + run_w * 0.11 + breathe * 0.015, -sw * 0.11 * run_w, 0.0)
	head.rotation = Vector3(-0.04 - run_w * 0.05, 0.0, 0.0)

	# legs: positive rotation.x swings leg forward (-Z)
	leg_l.rotation = Vector3(sw * 0.78 * run_w, 0, 0)
	leg_r.rotation = Vector3(-sw * 0.78 * run_w, 0, 0)
	knee_l.rotation = Vector3(-maxf(0.0, -cw) * 1.05 * run_w - 0.06, 0, 0)
	knee_r.rotation = Vector3(-maxf(0.0, cw) * 1.05 * run_w - 0.06, 0, 0)
	foot_l.rotation = Vector3(0.05 + maxf(0.0, -sw) * 0.25 * run_w, 0, 0)
	foot_r.rotation = Vector3(0.05 + maxf(0.0, sw) * 0.25 * run_w, 0, 0)

	# arms (left swings opposite to left leg)
	sh_l.rotation = Vector3(-sw * 0.65 * run_w + 0.06, 0, -0.14 - 0.04 * run_w)
	el_l.rotation = Vector3(0.32 + maxf(0.0, sw) * 0.35 * run_w, 0, 0)
	wr_l.rotation = Vector3(0, 0, 0)

	# right arm carries the weapon, held in a ready guard; reduced swing while running
	sh_r.rotation = Vector3(0.12 - sw * 0.16 * run_w + breathe * 0.02, 0.0, 0.54 + 0.05 * run_w)
	el_r.rotation = Vector3(0.72 + maxf(0.0, -sw) * 0.14 * run_w, -0.06, 0.0)
	wr_r.rotation = Vector3(-0.05, 0.0, -0.05)

	# heelys riding stance: crouched forward lean, scissored feet, arms out for balance
	if _heely_mode and not _attacking and not _spin:
		var roll: float = clampf(move_speed, 0.0, 1.4)
		var wob: float = sin(_anim_time * 6.5)
		hips.position.y = 0.875 + absf(wob) * 0.014 * roll
		torso.rotation = Vector3(-0.12 + 0.05 * roll, wob * 0.07 * roll, 0.07)
		head.rotation = Vector3(0.11 - 0.03 * roll, -wob * 0.07 * roll, 0.0)
		hips.rotation.x = -0.06
		leg_l.rotation = Vector3(0.30, 0.0, -0.11)
		leg_r.rotation = Vector3(-0.34, 0.0, 0.11)
		knee_l.rotation = Vector3(-0.48 - 0.20 * roll, 0.0, 0.0)
		knee_r.rotation = Vector3(-0.60 + 0.18 * roll, 0.0, 0.0)
		foot_l.rotation = Vector3(0.06, 0.0, 0.0)
		foot_r.rotation = Vector3(0.06, 0.0, 0.0)
		sh_l.rotation = Vector3(-0.20 + wob * 0.12 * roll, 0.10, -0.82)
		el_l.rotation = Vector3(0.42, 0.0, 0.0)
		sh_r.rotation = Vector3(0.02 - wob * 0.08 * roll, -0.10, 0.78)
		el_r.rotation = Vector3(0.56, 0.0, 0.0)
	# hit flinch overlay
	if _flinch_t > 0.0:
		_flinch_t -= delta
		var fk: float = clampf(_flinch_t / 0.24, 0.0, 1.0)
		torso.rotation.x -= 0.38 * fk
		torso.rotation.z = 0.16 * fk
		head.rotation.x -= 0.28 * fk
		sh_l.rotation.z -= 0.35 * fk
		sh_r.rotation.z += 0.2 * fk

	# attack / special overlays
	if _spin or _spin_amount > 0.05:
		_apply_spin_pose(_spin_amount, sh_l, sh_r, el_l, el_r, torso, hips)
	elif _attacking:
		_attack_t += delta
		var p: float = clampf(_attack_t / _attack_dur, 0.0, 1.0)
		_apply_attack_pose(p, torso, hips, head, sh_l, sh_r, el_l, el_r, wr_l, wr_r, leg_l, leg_r, knee_l, knee_r, foot_l, foot_r)
		if _attack_t >= _attack_dur:
			_attacking = false
	_update_weapon_pose()


func _update_weapon_pose() -> void:
	if weapon_mount == null or weapon_key == "" or not is_inside_tree() or not is_instance_valid(piv.get("wrist_r", null)):
		return
	var hand_local: Vector3 = body.to_local((piv["wrist_r"] as Node3D).global_position)
	# blade direction in body space: forward (-Z), up (+Y), a little out to the right (+X)
	var dir := Vector3(0.30, 0.50, -0.81)
	if _attacking:
		var p: float = clampf(_attack_t / maxf(_attack_dur, 0.01), 0.0, 1.0)
		var swing: float = sin(p * PI)
		if _attack_style == 3:
			dir = Vector3(0.16, 0.52 - 0.34 * swing, -0.84 + 0.18 * swing)
		elif _attack_style == 4:
			dir = Vector3(0.42 - 0.82 * p, 0.42, -0.80)
		else:
			dir = Vector3(0.46 - 1.05 * p, 0.42 + 0.08 * swing, -0.80 - 0.12 * swing)
	elif _spin or _spin_amount > 0.05:
		dir = Vector3(0.10, 0.34, -0.94)
	dir = dir.normalized()
	weapon_mount.position = hand_local + dir * 0.06
	weapon_mount.quaternion = Quaternion(Vector3.UP, dir)


func _ease(p: float) -> float:
	p = clampf(p, 0.0, 1.0)
	return p * p * (3.0 - 2.0 * p)


func _seg(p: float, a: float, b: float) -> float:
	return clampf((p - a) / maxf(b - a, 0.0001), 0.0, 1.0)


func _apply_attack_pose(p: float, torso: Node3D, hips: Node3D, head: Node3D, sh_l: Node3D, sh_r: Node3D,
		el_l: Node3D, el_r: Node3D, wr_l: Node3D, wr_r: Node3D, leg_l: Node3D, leg_r: Node3D, knee_l: Node3D, knee_r: Node3D, foot_l: Node3D, foot_r: Node3D) -> void:
	match _attack_style:
		4:
			_apply_special_pose(p, torso, hips, head, sh_l, sh_r, el_l, el_r, leg_l, leg_r, knee_l, knee_r)
		3:
			_apply_heavy_pose(p, torso, hips, head, sh_l, sh_r, el_l, el_r, wr_r, leg_l, leg_r, knee_l, knee_r)
		0:
			# right-to-left horizontal slash
			var w: float = _ease(_seg(p, 0.0, 0.30))
			var a: float = _ease(_seg(p, 0.26, 0.58))
			var r: float = _ease(_seg(p, 0.60, 1.0))
			var yaw: float = lerpf(0.0, 0.72, w)
			yaw = lerpf(yaw, -0.9, a)
			yaw = lerpf(yaw, 0.0, r)
			torso.rotation.y = yaw
			torso.rotation.x += 0.10 * a * (1.0 - r)
			var arm_w := Vector3(-0.55, 0.15, 1.60)
			var arm_s := Vector3(1.38, -0.35, 0.38)
			var arm_now: Vector3 = arm_w.lerp(arm_s, a).lerp(Vector3(0.12, 0.0, 0.54), r)
			sh_r.rotation = arm_now
			el_r.rotation = Vector3(lerpf(0.62, 0.22, a), 0.0, 0.0)
			wr_r.rotation = Vector3(lerpf(-0.2, 0.5, a), 0.0, lerpf(0.3, -0.3, a))
			sh_l.rotation = Vector3(0.9 * a - 0.2, 0, -0.35 - 0.3 * a)
			el_l.rotation = Vector3(0.7, 0, 0)
			leg_r.rotation.x += 0.22 * a
			knee_r.rotation.x -= 0.18 * a
			leg_l.rotation.x -= 0.22 * a
		1:
			# backhand, left-to-right
			var w: float = _ease(_seg(p, 0.0, 0.28))
			var a: float = _ease(_seg(p, 0.24, 0.56))
			var r: float = _ease(_seg(p, 0.58, 1.0))
			var yaw: float = lerpf(0.0, -0.78, w)
			yaw = lerpf(yaw, 0.88, a)
			yaw = lerpf(yaw, 0.0, r)
			torso.rotation.y = yaw
			torso.rotation.x += 0.12 * a * (1.0 - r)
			var arm_w := Vector3(1.42, -0.25, 0.16)
			var arm_s := Vector3(0.55, 0.35, 1.62)
			sh_r.rotation = arm_w.lerp(arm_s, a).lerp(Vector3(0.12, 0.0, 0.54), r)
			el_r.rotation = Vector3(lerpf(0.25, 0.42, a), 0.0, 0.0)
			wr_r.rotation = Vector3(0.4, 0.0, lerpf(-0.4, 0.45, a))
			sh_l.rotation = Vector3(-0.2 + 0.5 * a, 0, -0.35 - 0.2 * a)
			el_l.rotation = Vector3(0.6, 0, 0)
			leg_l.rotation.x += 0.25 * a
			knee_l.rotation.x -= 0.2 * a
			leg_r.rotation.x -= 0.18 * a
		_:
			# overhead finisher
			var w: float = _ease(_seg(p, 0.0, 0.34))
			var a: float = _ease(_seg(p, 0.30, 0.62))
			var r: float = _ease(_seg(p, 0.64, 1.0))
			var yaw: float = lerpf(0.0, 0.22, w)
			yaw = lerpf(yaw, -0.18, a)
			yaw = lerpf(yaw, 0.0, r)
			torso.rotation.y = yaw
			torso.rotation.x = lerpf(torso.rotation.x, -0.22, w)
			torso.rotation.x = lerpf(torso.rotation.x, 0.46, a)
			torso.rotation.x = lerpf(torso.rotation.x, 0.10, r)
			hips.position.y -= 0.07 * a * (1.0 - 0.5 * r)
			var arm_w := Vector3(-0.35, 0.0, 2.72)
			var arm_s := Vector3(1.92, 0.0, 0.22)
			sh_r.rotation = arm_w.lerp(arm_s, a).lerp(Vector3(0.12, 0.0, 0.54), r)
			el_r.rotation = Vector3(lerpf(0.18, 0.12, a), 0.0, 0.0)
			wr_r.rotation = Vector3(lerpf(-0.3, 0.55, a), 0.0, 0.0)
			sh_l.rotation = arm_w.lerp(Vector3(1.75, 0.0, -0.28), a).lerp(Vector3(0.06, 0, -0.14), r)
			el_l.rotation = Vector3(lerpf(0.25, 0.15, a), 0.0, 0.0)
			leg_l.rotation.x += 0.42 * a * (1.0 - 0.5 * r)
			leg_r.rotation.x -= 0.36 * a * (1.0 - 0.5 * r)
			knee_l.rotation.x -= 0.35 * a
			knee_r.rotation.x -= 0.22 * a
			foot_l.rotation.x += 0.3 * a

	_apply_class_flourish(p, torso, hips, head, sh_l, sh_r, el_l, el_r, wr_l, wr_r, leg_l, leg_r, knee_l, knee_r)


func _apply_class_flourish(p: float, torso: Node3D, hips: Node3D, head: Node3D, sh_l: Node3D, sh_r: Node3D,
		el_l: Node3D, el_r: Node3D, wr_l: Node3D, wr_r: Node3D, leg_l: Node3D, leg_r: Node3D, knee_l: Node3D, knee_r: Node3D) -> void:
	if _attack_style == 4:
		return
	var c: String = _attack_class
	var swing: float = sin(clampf(p, 0.0, 1.0) * PI)
	if c == "heavy":
		# low wide stance, both hands driving the swing, heavy follow-through
		hips.position.y -= 0.055 * swing
		leg_l.rotation.x += 0.18 * swing
		leg_r.rotation.x -= 0.18 * swing
		knee_l.rotation.x -= 0.22 * swing
		knee_r.rotation.x -= 0.22 * swing
		sh_l.rotation = sh_l.rotation.lerp(Vector3(0.9, 0.0, -0.7), 0.55 * swing)
		el_l.rotation.x = lerpf(el_l.rotation.x, 0.45, 0.5 * swing)
		torso.rotation.x += 0.07 * swing
	elif c == "long":
		# lunge into the sweep — body slides forward, shoulders square, reach extended
		body.position.z = -0.19 * swing
		torso.rotation.x += 0.16 * swing
		head.rotation.x -= 0.08 * swing
		sh_r.rotation.x = lerpf(sh_r.rotation.x, 1.42, 0.5 * swing)
		sh_l.rotation.x = lerpf(sh_l.rotation.x, 1.15, 0.5 * swing)
		leg_r.rotation.x -= 0.28 * swing
		knee_r.rotation.x += 0.15 * swing
	elif c == "fast":
		# darting flurry: quick torso twist and a compact, forward-leaning stance
		torso.rotation.y += sin(p * TAU * 2.0) * 0.16
		torso.rotation.z = 0.10 * swing
		body.position.z = -0.07 * swing
		sh_l.rotation = sh_l.rotation.lerp(Vector3(0.7, 0.0, -0.95), 0.6 * swing)
		head.rotation.y += sin(p * TAU * 2.0) * 0.12
	elif c == "thrown":
		# wind the arm back over the shoulder, then whip it forward with a step
		var w: float = _ease(_seg(p, 0.0, 0.34))
		var a: float = _ease(_seg(p, 0.32, 0.62))
		var r: float = _ease(_seg(p, 0.66, 1.0))
		sh_r.rotation = Vector3(-0.95, 0.25, 0.95).lerp(Vector3(1.72, -0.25, 0.32), a).lerp(Vector3(0.12, 0.0, 0.54), r)
		sh_r.rotation.x = lerpf(sh_r.rotation.x, -0.55, w * (1.0 - a))
		el_r.rotation = Vector3(lerpf(1.15, 0.12, a), 0.0, 0.0)
		wr_r.rotation = Vector3(lerpf(-0.45, 0.55, a), 0.0, 0.0)
		sh_l.rotation = Vector3(0.55 * a, 0.0, -0.42 - 0.28 * a)
		el_l.rotation = Vector3(0.45, 0.0, 0.0)
		torso.rotation.y = lerpf(0.42, -0.48, a) * (1.0 - r)
		torso.rotation.x = lerpf(-0.10, 0.26, a) * (1.0 - r)
		leg_r.rotation.x = lerpf(0.0, 0.42, a * (1.0 - 0.6 * r))
		knee_r.rotation.x -= 0.2 * a


func _apply_heavy_pose(p: float, torso: Node3D, hips: Node3D, head: Node3D, sh_l: Node3D, sh_r: Node3D,
		el_l: Node3D, el_r: Node3D, wr_r: Node3D, leg_l: Node3D, leg_r: Node3D, knee_l: Node3D, knee_r: Node3D) -> void:
	var w: float = _ease(_seg(p, 0.0, 0.42))
	var a: float = _ease(_seg(p, 0.40, 0.62))
	var r: float = _ease(_seg(p, 0.64, 1.0))
	# crouch wind-up with weapon raised in both hands, then a ground-shaking overhead slam
	torso.rotation.x = lerpf(torso.rotation.x, -0.34, w)
	torso.rotation.x = lerpf(torso.rotation.x, 0.62, a)
	torso.rotation.x = lerpf(torso.rotation.x, 0.08, r)
	hips.position.y -= (0.12 * w * (1.0 - a) + 0.17 * a * (1.0 - 0.6 * r))
	head.rotation.x = lerpf(-0.05, 0.2, a) * (1.0 - r)
	var arm_w := Vector3(-0.25, 0.0, 2.80)
	var arm_s := Vector3(1.95, 0.0, 0.25)
	sh_r.rotation = arm_w.lerp(arm_s, a).lerp(Vector3(0.12, 0.0, 0.54), r)
	el_r.rotation = Vector3(lerpf(0.55, 0.05, a), 0.0, 0.0)
	wr_r.rotation = Vector3(lerpf(-0.3, 0.6, a), 0.0, 0.0)
	sh_l.rotation = arm_w.lerp(Vector3(1.92, 0.0, -0.25), a).lerp(Vector3(0.06, 0.0, -0.14), r)
	el_l.rotation = Vector3(lerpf(0.55, 0.05, a), 0.0, 0.0)
	leg_l.rotation.x += lerpf(0.0, 0.62, a * (1.0 - 0.6 * r)) + 0.25 * w * (1.0 - a)
	leg_r.rotation.x -= lerpf(0.0, 0.5, a * (1.0 - 0.6 * r))
	knee_l.rotation.x -= 0.55 * (w * (1.0 - a) + a * (1.0 - 0.5 * r))
	knee_r.rotation.x -= 0.42 * (w * (1.0 - a) + a * (1.0 - 0.5 * r))


func _apply_special_pose(p: float, torso: Node3D, hips: Node3D, head: Node3D, sh_l: Node3D, sh_r: Node3D,
		el_l: Node3D, el_r: Node3D, leg_l: Node3D, leg_r: Node3D, knee_l: Node3D, knee_r: Node3D) -> void:
	var up: float = _ease(_seg(p, 0.0, 0.16))
	var down: float = _ease(_seg(p, 0.84, 1.0))
	var k: float = up * (1.0 - down)
	sh_l.rotation = Vector3(0.35, 0.0, lerpf(-0.14, -1.48, k))
	sh_r.rotation = Vector3(0.35, 0.0, lerpf(0.24, 1.48, k))
	el_l.rotation = Vector3(lerpf(0.32, 0.08, k), 0.0, 0.0)
	el_r.rotation = Vector3(lerpf(0.92, 0.08, k), 0.0, 0.0)
	torso.rotation.x = lerpf(0.05, 0.16, k)
	hips.position.y = 0.95 - 0.08 * k + sin(p * 30.0) * 0.015 * k
	leg_l.rotation.x = 0.18 * k
	leg_r.rotation.x = -0.18 * k
	knee_l.rotation.x = -0.28 * k
	knee_r.rotation.x = -0.28 * k


func _apply_spin_pose(k: float, sh_l: Node3D, sh_r: Node3D, el_l: Node3D, el_r: Node3D, torso: Node3D, hips: Node3D) -> void:
	sh_l.rotation.z = lerpf(sh_l.rotation.z, -1.48, k)
	sh_r.rotation.z = lerpf(sh_r.rotation.z, 1.48, k)
	sh_l.rotation.x = lerpf(sh_l.rotation.x, 0.2, k)
	sh_r.rotation.x = lerpf(sh_r.rotation.x, 0.2, k)
	el_l.rotation.x = lerpf(el_l.rotation.x, 0.08, k)
	el_r.rotation.x = lerpf(el_r.rotation.x, 0.08, k)
	torso.rotation.x = lerpf(torso.rotation.x, 0.16, k)
	hips.position.y -= 0.06 * k
