class_name BattleController
extends Node3D
## Tactical layer director: builds the arena, spawns the player / allies / waves, runs the
## objective + territory-control state, resolves loot and XP, and emits battle_won/lost.

signal battle_won(summary: Dictionary)
signal battle_lost(summary: Dictionary)

const WAVE_TAUNTS := [
	"You call that a hall pass?", "Nobody walks out of here looking cool.", "The bell already rang for you.",
	"Detention is just a room. We have lots of rooms.", "Recess is cancelled. Permanently.",
	"Hope you brought a permission slip.", "Teachers said to keep it PG. We'll try.",
	"Pinecrest remembers everyone who ever lost here.", "This hall has a dress code: defeat.",
	"Last kid who came through here now sharpens our pencils."
]
const VICTORY_LINES := {
	"rm101": "Room 1A is yours. Ms. Petunia would be... concerned.",
	"east_hall": "The East Hallway reports to you now. Lockers salute.",
	"little_yard": "Recess is back on the menu.",
	"cafeteria": "The lunch line answers to a new boss.",
	"gym": "Home court advantage: acquired.",
	"art_room": "Your portrait is going on the wall. In paint.",
	"library": "Quiet, please. The new owner is thinking.",
	"computer_lab": "Administrator privileges granted.",
	"science_lab": "Hypothesis confirmed: you are a problem.",
	"big_yard": "The whole school just saw that.",
	"admin": "Your permanent record has been... updated.",
	"auditorium": "The microphone is yours. So is Pinecrest."
}

var battle_id: String = ""
var territory_id: String = ""
var territory: Dictionary = {}
var encounter_data: Dictionary = {}
var faction_data: Dictionary = {}
var faction_color: Color = Color(0.3, 0.5, 0.9)
var faction_short: String = "RIVALS"
var level: int = 1
var grade: int = 1
var leader_id: String = ""
var leader_data: Dictionary = {}
var autoplay: bool = false

var state: String = "intro"
var waves: Array = []
var wave_index: int = -1
var wave_count: int = 0
var wave_timer: float = 0.0
var total_units: int = 1
var kills: int = 0
var leader_killed: bool = false
var control_pct: float = 0.0
var skirmish_points: Array = []
var skirmish_momentum: float = 0.0
var _push_msg_cd: float = 0.0
var battle_time: float = 0.0
var damage_dealt: float = 0.0
var elapsed: float = 0.0
var xp_gained: int = 0
var money_gained: int = 0
var levels_gained: int = 0
var items_collected: Array = []
var _spawn_counter: int = 0

var arena_info: Dictionary = {}
var arena_bounds: Rect2 = Rect2(-10, -10, 20, 20)
var attack_tokens: Dictionary = {}      # enemy instance id -> true (melee attacker slots)
const MAX_MELEE_ATTACKERS := 3
const PA_LINES := [
	"This is your principal. Please stop redistributing the cafeteria tables.",
	"Attention: finish the eyebrows before you spray-paint the staff photos.",
	"The trophy case is not a suggestion box. Stop writing us notes.",
	"Hall passes visible at all times. Also stop stealing my parking spot.",
]
const MAX_ACTIVE_ENEMIES := 64          # crowd cap; excess wave spawns stream in as enemies fall
const HORDE_GROWTH := 0.30              # hall-monitor headcount growth per territory level
var pending_spawns: Array = []          # [{arch, count}] queued for the current wave
var pending_spawn_t: float = 0.0
var active_crew: Array = []
var arena_params: Dictionary = {}
var player: Player
var allies: Array = []
var leader_node: Enemy = null
var hud: BattleHUD
var danger_zones: Array = []

var combo_count: int = 0
var combo_timer: float = 0.0
var combo_best: int = 0
var trauma: float = 0.0
var _hitstop_token: int = 0
var bookworm_whisper_active: bool = false
var _admin_shield_t: float = 9.0
var _hilda_wave_t: float = 5.0
var queue_serving: int = 0
var modifier: String = "none"
var hq_unlocked: bool = false
var war_gates: Array = []
var _war_rally_used: bool = false
var _phase2_done: Dictionary = {}
var _extras_leo: bool = false
var _extras_sam: bool = false
var _extras_riley: bool = false
var _extras_timmy: bool = false
var _intro_surfaced: bool = false
var _milo_call_i: int = 0
var _boss_second_voiced: bool = false
var _last_bark_crew: String = ""
var _pa_i: int = 0
var _hitstop_restore: float = 1.0
var _ending_started: bool = false
var _intro_label: String = ""
var _dex_mark = null
var _wren_used: bool = false
var _milo_tick_t: float = 6.0
var _principal_record_t: float = 8.0
var _tank_voiced: bool = false
var _admin_swap_t: float = 7.0
var _admin_pa_announced: bool = false
var _banter_done: bool = false
# ---- whole-school war mode (base capture / armies / crowd units)
var war_mode: bool = false
var war_bases: Array = []
var war_markers: Array = []
var war_enemy_cap: int = 165
var war_ally_cap: int = 70
var war_spawn_t: float = 0.0
var war_ally_spawn_t: float = 0.0
var war_capture_t: float = 0.0
var war_hud_banner_t: float = 0.0
var war_momentum: float = 0.0
var war_frontline_name: String = ""


func start(p_territory_id: String, p_autoplay: bool = false) -> void:
	territory_id = p_territory_id
	autoplay = p_autoplay
	territory = GameData.territory(territory_id)
	encounter_data = GameData.encounter(territory_id)
	level = int(territory.get("level", 1)) + int(Game.state.get("ng_plus", 0)) * 5
	grade = int(territory.get("grade", 1))
	faction_data = GameData.faction(str(territory.get("faction", "")))
	faction_color = Color(str(faction_data.get("color", "#3f86f0")))
	faction_short = str(faction_data.get("short", "RIVALS"))
	leader_id = str(territory.get("leader", ""))
	modifier = Game.active_modifier
	waves = encounter_data.get("waves", [])
	wave_count = waves.size()
	war_mode = str(encounter_data.get("mode", "")) == "war"

	# ---- arena geometry
	var layout: String = str(territory.get("layout", "classroom_wing"))
	arena_info = ArenaBuilder.build(self, layout)
	arena_bounds = arena_info.get("bounds", arena_bounds)
	arena_params = arena_info.get("params", {})
	_build_environment()
	_build_floor_collider()
	_apply_twist(str(territory.get("twist", "")))

	# ---- HUD
	hud = BattleHUD.new()
	add_child(hud)
	hud.setup(self)

	# ---- player & allies
	var pspawn: Vector3 = arena_info.get("player_spawn", Vector3.ZERO)
	player = Player.new()
	add_child(player)
	player.setup_player(self, autoplay)
	if modifier == "no_snacks":
		player.snacks_left = 0
	if modifier != "none" and hud != null:
		hud.quick_feed("CHALLENGE ACTIVE: %s" % Game.modifier_label(), Color(1.0, 0.82, 0.42))
	player.global_position = Vector3(pspawn.x, 0.02, pspawn.z)
	player.rotation.y = 0.0
	player.cam_yaw = 0.0

	var stats: Dictionary = player.stats
	var ally_count: int = int(stats.get("allies", 1))
	var ally_spawns: Array = arena_info.get("ally_spawns", [])
	active_crew = Game.active_companions()
	if not war_mode and active_crew.size() >= 5 and ally_count >= 5:
		ally_count += 1  # make room for a literal extra (Quiet Samantha, Timmy, Riley...)

	for i in range(ally_count):
		var a := Ally.new()
		add_child(a)
		var apos: Vector3 = helper_ally_pos(pspawn, ally_spawns, i)
		var comp: Dictionary = active_crew[i] if i < active_crew.size() else {}
		a.setup_ally(self, i, apos, comp)
		a.died.connect(_noop_ally_died)
		allies.append(a)
		if i == 0 and not comp.is_empty() and hud != null:
			hud.quick_feed("%s:  \"%s\"" % [str(comp.get("name", "Crew")), str(comp.get("quote", ""))], Color(0.68, 0.95, 0.82))

	# ---- unit accounting for territory control
	total_units = 1
	if war_mode:
		total_units = 600
	for w in waves:
		var wboss: bool = w.has("leader") or bool(w.get("boss", false))
		for sp in w.get("spawns", []):
			var base_c: int = int(sp.get("count", 0))
			total_units += base_c if wboss else _horde_count(str(sp.get("arch", "hall_monitor")), base_c)
		if w.has("leader"):
			total_units += 5
	total_units = max(1, total_units)
	if war_mode:
		total_units = 600
	pending_spawns.clear()
	if not war_mode:
		_setup_skirmish()

	# ---- signals / music / input
	Game.level_up.connect(_on_level_up)
	var mus_name: String = str(encounter_data.get("music", "battle"))
	if mus_name == "" or mus_name == "battle":
		if int(Game.state.get("ng_plus", 0)) > 0:
			mus_name = "ngplus"
		elif grade >= 5:
			mus_name = "afterschool"
	Audio.play_music(mus_name, 0.8, true)
	if not autoplay:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	var chapter: Dictionary = GameData.grade(grade)
	_intro_label = str(chapter.get("chapter", "CHAPTER")) + "  //  " + str(chapter.get("title", ""))
	hud.show_intro(str(territory.get("name", "Battlefield")), _intro_label, str(encounter_data.get("title", "")), faction_color)
	state = "intro"
	wave_timer = 2.1
	wave_index = -1
	control_pct = 0.0


func _horde_count(arch: String, base_count: int) -> int:
	if base_count <= 0:
		return 0
	# Crowd growth kicks in from level 6 onward, keeping early territories fair while
	# late battles (Library → Auditorium) turn into large-scale schoolwide brawls.
	var steps: float = maxf(0.0, float(level - 5))
	var mult: float = 1.0
	match arch:
		"hall_monitor":
			mult = 1.0 + HORDE_GROWTH * steps
		"bully":
			mult = 1.0 + 0.10 * steps
		"dodgeballer":
			mult = 1.0 + 0.06 * steps
		"prefect":
			mult = 1.0
		_:
			mult = 1.0 + 0.15 * steps
	var n: int = maxi(base_count, int(round(float(base_count) * mult)))
	if arch == "dodgeballer":
		n = mini(n, 5)
	return n


func _queue_group(arch: String, count: int) -> void:
	if count <= 0:
		return
	pending_spawns.append({"arch": arch, "count": count})


func _flush_spawn_queue(max_batch: int) -> void:
	var active: int = get_tree().get_nodes_in_group("enemies").size()
	var budget: int = mini(max_batch, MAX_ACTIVE_ENEMIES - active)
	while budget > 0 and not pending_spawns.is_empty():
		var g: Dictionary = pending_spawns[0]
		var n: int = mini(int(g.get("count", 0)), budget)
		if n <= 0:
			pending_spawns.pop_front()
			continue
		_spawn_group(str(g.get("arch", "hall_monitor")), n)
		g["count"] = int(g.get("count", 0)) - n
		if int(g["count"]) <= 0:
			pending_spawns.pop_front()
		active = get_tree().get_nodes_in_group("enemies").size()
		budget = mini(max_batch, MAX_ACTIVE_ENEMIES - active)


func request_attack_token(e) -> bool:
	# At most two melee enemies wind up at once, so fights read as duels instead of a blender.
	var id: int = e.get_instance_id()
	if attack_tokens.has(id):
		return true
	for k in attack_tokens.keys():
		var other = instance_from_id(int(k))
		if other == null or not is_instance_valid(other) or other.get("dead") == true:
			attack_tokens.erase(k)
	var cap: int = 1 if (territory_id == "administration" and leader_id == "admin_admin") else MAX_MELEE_ATTACKERS
	if attack_tokens.size() >= cap:
		return false
	attack_tokens[id] = true
	if territory_id == "administration" and leader_id == "admin_admin" and hud != null:
		queue_serving += 1
		var offs: Array = e.stats.get("offenses", ["LOITERING"])
		hud.quick_feed("NOW SERVING #%d: %s" % [queue_serving, str(offs[randi() % max(1, offs.size())])], Color(0.86, 0.92, 1.0))
	return true


func release_attack_token(e) -> void:
	if e != null and is_instance_valid(e):
		attack_tokens.erase(e.get_instance_id())


func helper_ally_pos(pspawn: Vector3, ally_spawns: Array, i: int) -> Vector3:
	if i < ally_spawns.size():
		return ally_spawns[i]
	var a: float = -0.6 + float(i) * 0.4
	return pspawn + Vector3(sin(a) * 2.0, 0, cos(a) * 1.2)


func _noop_ally_died(_a) -> void:
	pass


func _exit_tree() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), 0.0)
	Engine.time_scale = 1.0
	_hitstop_token += 1
	if Game.level_up.is_connected(_on_level_up):
		Game.level_up.disconnect(_on_level_up)
	call_deferred("_cleanup_mouse")


func _cleanup_mouse() -> void:
	pass


func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = Assets.tex("sky")
	sky.sky_material = pano
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.76, 0.86)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_floor_collider() -> void:
	var body := StaticBody3D.new()
	body.name = "FloorBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var b: Rect2 = arena_bounds
	# a generous slab under the whole arena: walkable top at y = 0
	shape.size = Vector3(b.size.x + 8.0, 1.0, b.size.y + 8.0)
	cs.shape = shape
	cs.position = Vector3(b.position.x + b.size.x * 0.5, -0.5, b.position.y + b.size.y * 0.5)
	body.add_child(cs)
	add_child(body)


func _apply_twist(twist: String) -> void:
	if twist == "":
		return
	var ctr: Vector3 = Vector3(arena_bounds.position.x + arena_bounds.size.x * 0.5, 0.0, arena_bounds.position.y + arena_bounds.size.y * 0.5)
	if twist == "night":
		for ch in get_children():
			if ch is WorldEnvironment and ch.environment != null:
				ch.environment.ambient_light_color = Color(0.24, 0.28, 0.44)
				ch.environment.ambient_light_energy = 0.45
				ch.environment.fog_enabled = true
				ch.environment.fog_light_color = Color(0.12, 0.16, 0.26)
				ch.environment.fog_density = 0.006
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.84, 0.56)
		lamp.light_energy = 2.2
		lamp.omni_range = 26.0
		add_child(lamp)
		lamp.global_position = ctr + Vector3(0, 5.2, 0)
	elif twist == "extra_platforms":
		for i in range(3):
			var h: float = 0.75 + i * 0.65
			var p: Vector3 = ctr + Vector3(-6.0 + i * 5.5, h * 0.5, -2.0 + i * 2.0)
			_twist_box(p, Vector3(2.8, h, 2.8), Color(0.28, 0.56, 0.86))
	elif twist == "blocked_doors":
		for i in range(3):
			var p: Vector3 = ctr + Vector3(-10.0 + i * 10.0, 0.62, 6.5 if i != 1 else -6.5)
			_twist_box(p, Vector3(5.2, 1.24, 0.7), Color(0.86, 0.46, 0.28))


func _twist_box(p: Vector3, sz: Vector3, col: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)
	body.global_position = p


# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	if state == "won" or state == "lost":
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), 0.0)
		_update_camera_shake(delta)
		return
	_tick_battle_gags(delta)
	battle_time += delta
	elapsed += delta
	_update_camera_shake(delta)
	# safety net: if the player somehow falls out of the world or leaves the arena, put them back
	if player != null and is_instance_valid(player) and not player.dead:
		var pp: Vector3 = player.global_position
		if pp.y < -3.0 or not arena_bounds.grow(1.5).has_point(Vector2(pp.x, pp.z)):
			var ps: Vector3 = arena_info.get("player_spawn", Vector3.ZERO)
			player.global_position = Vector3(ps.x, 0.06, ps.z)
			player.velocity = Vector3.ZERO
			if hud != null:
				hud.show_banner("WATCH YOUR STEP", "Back on your feet — stay inside the school", 1.8, Color(0.55, 0.9, 1.0))
	# zones & combo expiry
	if not danger_zones.is_empty():
		var kept: Array = []
		for z in danger_zones:
			if float(z.get("until", 0.0)) >= battle_time:
				kept.append(z)
		danger_zones = kept
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_count = 0

	match state:
		"intro":
			wave_timer -= delta
			if wave_timer <= 0.0:
				if war_mode:
					_start_war()
				else:
					_next_wave()
		"war":
			_war_update(delta)
		"between_waves":
			wave_timer -= delta
			if wave_timer <= 0.0:
				_next_wave()
		"fighting":
			# stream queued reinforcements into the arena up to the crowd cap
			if not pending_spawns.is_empty():
				pending_spawn_t -= delta
				if pending_spawn_t <= 0.0:
					pending_spawn_t = 0.35
					_flush_spawn_queue(6)
			if skirmish_points.is_empty():
				# fallback before/without skirmish: kill-progress readout
				var done: int = kills + (5 if leader_killed else 0)
				control_pct = clampf(float(done) / float(max(1, total_units)), 0.0, 0.98)
			else:
				_update_skirmish(delta)
			var alive: Array = get_tree().get_nodes_in_group("enemies")
			if alive.is_empty() and pending_spawns.is_empty():
				if wave_index + 1 >= wave_count:
					_victory()
				else:
					state = "between_waves"
					wave_timer = 1.55
					Audio.sfx("ui_confirm", 1.0, -5.0)
					hud.game_message("AREA CLEAR!  NEXT WAVE INCOMING...", Color(0.75, 1.0, 0.85))
					# catch your breath between waves: recover 18% max HP
					if player != null and is_instance_valid(player) and not player.dead:
						var heal_amt: float = minf(player.max_hp - player.hp, player.max_hp * 0.28)
						if heal_amt > 1.0:
							player.hp += heal_amt
							Fx.heal(self, player.global_position)
							Fx.damage_number(self, player.head_pos() + Vector3(0, 0.25, 0), "+%d" % int(round(heal_amt)), Color(0.55, 1.0, 0.6), true)
		_:
			pass


func _setup_skirmish() -> void:
	skirmish_points.clear()
	skirmish_momentum = 0.0
	_push_msg_cd = 0.0
	if player == null or arena_bounds.size.x < 6.0:
		return
	var ps: Vector3 = Vector3(player.global_position.x, 0.0, player.global_position.z)
	var ctr: Vector3 = Vector3(arena_bounds.position.x + arena_bounds.size.x * 0.5, 0.0, arena_bounds.position.y + arena_bounds.size.y * 0.5)
	var cval = arena_info.get("center", ctr)
	ctr = Vector3(cval.x, 0.0, cval.z)
	var axis: Vector3 = ctr - ps
	axis.y = 0.0
	if axis.length() < 1.5:
		axis = Vector3(0, 0, -1)
	axis = axis.normalized()
	var perp: Vector3 = Vector3(-axis.z, 0.0, axis.x)
	# Ring pair sits on the first push toward the arena centre, not at the far end of the
	# map: the player can contest both overlapping rings from the middle right away, and
	# enemies marching on the player naturally contest them.
	var ctr_v: Vector3 = ctr - ps
	ctr_v.y = 0.0
	var dist_ctr: float = ctr_v.length()
	var ahead: float = clampf(dist_ctr * 0.45, 3.8, 8.5)
	var mid3: Vector3 = _clamp_inside_arena(ps + axis * ahead)
	var off: float = 2.75
	var p1: Vector3 = _clamp_inside_arena(mid3 + perp * off)
	var p2: Vector3 = _clamp_inside_arena(mid3 - perp * off)
	p1.y = 0.0
	p2.y = 0.0
	# make A the one closer to the left of the player->center axis (stable labels)
	if (p1 - p2).dot(perp) < 0.0:
		var tmp: Vector3 = p1
		p1 = p2
		p2 = tmp
	_make_skirmish_point(0, p1, -0.15)
	_make_skirmish_point(1, p2, -0.25)


func _make_skirmish_point(idx: int, pos: Vector3, start_t: float) -> void:
	var root3 := Node3D.new()
	root3.position = pos
	add_child(root3)
	# pole
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.055
	pm.bottom_radius = 0.07
	pm.height = 2.5
	pole.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.78, 0.82, 0.88)
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pole.material_override = pmat
	pole.position = Vector3(0, 1.25, 0)
	root3.add_child(pole)
	# flag
	var flag := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.78, 0.46, 0.05)
	flag.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.95, 0.35, 0.3)
	fmat.emission_enabled = true
	fmat.emission = Color(0.95, 0.35, 0.3)
	fmat.emission_energy_multiplier = 1.2
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flag.material_override = fmat
	flag.position = Vector3(0.42, 2.05, 0)
	root3.add_child(flag)
	# ground ring
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.95
	tm.outer_radius = 3.18
	tm.rings = 8
	tm.ring_segments = 28
	ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.95, 0.42, 0.34)
	rmat.emission_enabled = true
	rmat.emission = Color(0.95, 0.42, 0.34)
	rmat.emission_energy_multiplier = 1.35
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rmat
	ring.position = Vector3(0, 0.07, 0)
	root3.add_child(ring)
	skirmish_points.append({"idx": idx, "label": "AB"[idx], "pos": pos, "t": start_t, "owner": "enemy", "root": root3, "ring_mat": rmat, "flag_mat": fmat, "counter_t": 13.0, "capture_cd": 0.0})


func _skirmish_count_in(pos: Vector3, group: String) -> int:
	var n: int = 0
	for o in get_tree().get_nodes_in_group(group):
		if o == null or not is_instance_valid(o) or bool(o.get("dead")):
			continue
		var op: Vector3 = o.global_position
		if Vector2(op.x - pos.x, op.z - pos.z).length() <= 3.25:
			n += 1
	return n


func _skirmish_capture(pt: Dictionary, new_owner: String) -> void:
	pt.owner = new_owner
	var lbl: String = str(pt.label)
	var pos: Vector3 = pt.pos
	if new_owner == "player":
		if hud != null:
			hud.show_banner("POINT %s CAPTURED" % lbl, "PUSH! HOLD BOTH POINTS TO DRIVE THE FRONT LINE", 1.7, Color(0.35, 0.95, 0.82))
		Audio.sfx("ui_confirm", 1.12, -2.0)
		Fx.ring(self, pos + Vector3(0, 0.12, 0), 3.4, Color(0.35, 0.95, 0.82), 0.35, 0.45)
		if player != null and is_instance_valid(player) and not player.dead:
			var heal_amt: float = minf(player.max_hp - player.hp, player.max_hp * 0.08)
			if heal_amt > 1.0:
				player.hp += heal_amt
		pt.counter_t = 13.0
	else:
		if hud != null:
			hud.show_banner("POINT %s LOST" % lbl, "THEY'RE PUSHING BACK — RETAKEN IT!", 1.7, Color(1.0, 0.45, 0.36))
		Audio.sfx("ui_back", 0.9, -3.0)
		Fx.ring(self, pos + Vector3(0, 0.12, 0), 3.4, Color(1.0, 0.45, 0.36), 0.35, 0.45)


func _update_skirmish(delta: float) -> void:
	if skirmish_points.is_empty() or player == null or not is_instance_valid(player):
		return
	var sum_t: float = 0.0
	var ppos: Vector3 = player.global_position
	for pt in skirmish_points:
		var pos: Vector3 = pt.pos
		var p_in: bool = (not player.dead) and Vector2(ppos.x - pos.x, ppos.z - pos.z).length() <= 3.25
		var a_n: int = _skirmish_count_in(pos, "allies")
		var e_n: int = _skirmish_count_in(pos, "enemies")
		var pres: float = (1.25 if p_in else 0.0) + float(a_n) * 0.25 - float(e_n) * 0.30
		if not p_in and a_n == 0 and e_n == 0:
			pres -= 0.18  # unopposed enemy front drifts the point back
		var t: float = clampf(float(pt.t) + pres * 0.10 * delta, -1.0, 1.0)
		pt.t = t
		pt.capture_cd = maxf(0.0, float(pt.get("capture_cd", 0.0)) - delta)
		var own: String = str(pt.owner)
		if t >= 0.18 and own != "player":
			_skirmish_capture(pt, "player")
		elif t <= -0.18 and own != "enemy":
			_skirmish_capture(pt, "enemy")
		# ring/flag colour reflects push state
		own = str(pt.owner)
		var col: Color = Color(0.3, 0.95, 0.82) if own == "player" else Color(0.95, 0.36, 0.3)
		if p_in and e_n > 0:
			col = col.lerp(Color(1.0, 0.85, 0.36), 0.5 + 0.35 * sin(battle_time * 9.0))
		(pt.ring_mat as StandardMaterial3D).albedo_color = col
		(pt.ring_mat as StandardMaterial3D).emission = col
		(pt.flag_mat as StandardMaterial3D).albedo_color = col
		(pt.flag_mat as StandardMaterial3D).emission = col
		# enemy counterattack squad marches on player-held points
		if own == "player":
			pt.counter_t = float(pt.get("counter_t", 0.0)) - delta
			if float(pt.counter_t) <= 0.0:
				if enemies_alive() + pending_spawns.size() < 18 and int(pt.get("squads", 0)) < 2:
					pt.squads = int(pt.get("squads", 0)) + 1
					pt.counter_t = 18.0
					var arch: String = "hall_monitor"
					if level >= 6:
						arch = "dodgeballer"
					if level >= 10:
						arch = "prefect"
					for k in range(2):
						var ang: float = float(k) * PI + randf_range(-0.4, 0.4)
						var sp: Vector3 = _clamp_inside_arena(pos + Vector3(cos(ang) * 5.2, 0.0, sin(ang) * 5.2))
						var scaled: Dictionary = GameData.archetype_scaled(arch, max(1, level - 1))
						var e: Enemy = _spawn_enemy(scaled, sp, float(_spawn_counter) * 2.399963)
						_spawn_counter += 1
						e.died.connect(_on_enemy_died)
					if hud != null:
						hud.quick_feed("COUNTERATTACK AT POINT %s!" % str(pt.label), Color(1.0, 0.62, 0.4))
						Fx.ring(self, pos + Vector3(0, 0.1, 0), 2.5, Color(1.0, 0.5, 0.35), 0.35, 0.4)
				else:
					pt.counter_t = 4.0
		sum_t += t
	skirmish_momentum = sum_t / float(skirmish_points.size())
	control_pct = clampf((skirmish_momentum + 1.0) * 0.5, 0.02, 0.98)
	if skirmish_momentum > 0.45:
		# holding both points: morale push — steady regen + extra damage (in Actor)
		if not player.dead:
			player.hp = minf(player.max_hp, player.hp + player.max_hp * 0.012 * delta)
		_push_msg_cd = maxf(0.0, _push_msg_cd - delta)
		if _push_msg_cd <= 0.0 and hud != null:
			_push_msg_cd = 14.0
			hud.game_message("HOLDING BOTH POINTS — YOU'RE PUSHING THE FRONT!", Color(0.4, 1.0, 0.85))
	elif skirmish_momentum < -0.60:
		_push_msg_cd = maxf(0.0, _push_msg_cd - delta)
		if _push_msg_cd <= 0.0 and hud != null:
			_push_msg_cd = 14.0
			hud.game_message("THEY'RE PUSHING US BACK — TAKE A POINT!", Color(1.0, 0.5, 0.38))


func _update_camera_shake(delta: float) -> void:
	trauma = maxf(0.0, trauma - delta * 1.8)
	if not is_instance_valid(player) or player.cam == null:
		return
	var sh: float = trauma * trauma
	if sh > 0.001:
		player.cam.h_offset = randf_range(-1.0, 1.0) * 0.28 * sh
		player.cam.v_offset = randf_range(-1.0, 1.0) * 0.22 * sh
		player.cam.rotation.z = randf_range(-1.0, 1.0) * 0.035 * sh
	else:
		player.cam.h_offset = 0.0
		player.cam.v_offset = 0.0
		player.cam.rotation.z = 0.0


func add_shake(amount: float) -> void:
	amount = amount * (float(Settings.shake_scale) if has_node("/root/Settings") else 1.0)
	trauma = clampf(trauma + amount, 0.0, 1.0)


func request_hitstop(duration: float) -> void:
	duration = duration * (float(Settings.hitstop_scale) if has_node("/root/Settings") else 1.0)
	if duration <= 0.0 or state == "won" or state == "lost":
		return
	_hitstop_token += 1
	var token: int = _hitstop_token
	if Engine.time_scale > 0.5:
		_hitstop_restore = Engine.time_scale
	elif _hitstop_restore < 0.5:
		_hitstop_restore = 1.0
	Engine.time_scale = 0.1
	await get_tree().create_timer(duration, true, false, true).timeout
	if token == _hitstop_token and is_inside_tree():
		Engine.time_scale = _hitstop_restore


func allow_player_camera() -> bool:
	return state != "won" and state != "lost" and not get_tree().paused


# ------------------------------------------------------------------ waves & spawning
func _next_wave() -> void:
	wave_index += 1
	if wave_index >= wave_count:
		_victory()
		return
	if wave_index >= waves.size():
		_victory()
		return
	state = "fighting"
	var w: Dictionary = waves[wave_index]
	var boss_wave: bool = bool(w.get("boss", false)) or w.has("leader")
	var banner_text: String = str(w.get("banner", "WAVE %d" % (wave_index + 1)))
	# queue normal groups scaled by territory level; the crowd cap streams them in
	pending_spawns.clear()
	pending_spawn_t = 0.0
	for _pt in skirmish_points:
		_pt["counter_t"] = maxf(float(_pt.get("counter_t", 13.0)), 11.0)
		_pt["squads"] = 0
	for sp in w.get("spawns", []):
		var arch: String = str(sp.get("arch", "hall_monitor"))
		var base_count: int = int(sp.get("count", 1))
		var count: int = base_count if (boss_wave or bool(w.get("no_horde", false))) else _horde_count(arch, base_count)
		_queue_group(arch, count)
	_flush_spawn_queue(MAX_ACTIVE_ENEMIES)
	# leader
	if w.has("leader"):
		var lid: String = str(w.get("leader", leader_id))
		var lscaled: Dictionary = GameData.leader_scaled(lid, level)
		leader_data = lscaled
		var far_pos: Vector3 = _pick_leader_spawn()
		leader_node = _spawn_enemy(lscaled, far_pos, 0.0)
		var lhm: float = float(w.get("leader_hp_mult", 1.0))
		if absf(lhm - 1.0) > 0.001:
			leader_node.max_hp *= lhm
			leader_node.hp = leader_node.max_hp
		var las: float = float(w.get("leader_attack_scale", 1.0))
		if absf(las - 1.0) > 0.001:
			leader_node.attack_scale *= las
		leader_node.died.connect(_on_enemy_died)
		leader_node.add_to_group("boss")
		Audio.sfx("roar", 0.9, 0.0)
		add_shake(0.35)
	# banner + audio
	if w.has("leader"):
		var lname: String = str(leader_data.get("name", "LEADER")).to_upper()
		var quote: String = str(leader_data.get("quote", "..."))
		if quote.length() > 92:
			quote = quote.substr(0, 89) + "..."
		hud.show_banner(lname, "“" + quote + "”", 3.3, Color(1.0, 0.75, 0.38), true)
		Audio.play_music("boss_after" if (int(Game.state.get("ng_plus", 0)) > 0 or grade >= 5) else "boss", 0.6)
		Audio.sfx("roar", 0.82, -5.0)
		var lidb: String = str(w.get("leader", leader_id))
		var bvid: String = "boss_" + lidb
		if Audio.has_voice(bvid):
			Audio.voice(bvid)
		if lidb == "lunch_lady_hilda" and _crew_active("tank") and hud != null:
			hud.quick_feed("TANK: \"Ma'am, that is not a ladle.\"", Color(0.95, 0.9, 0.72))
		if lidb == "the_bookworm" and hud != null:
			hud.quick_feed("THE BOOKWORM: \"Shhh! This is a library.\"", Color(0.78, 0.85, 0.98))
	else:
		var taunt: String = str(WAVE_TAUNTS[(wave_index + level * 3 + int(territory_id.hash()) % 5) % WAVE_TAUNTS.size()])
		if wave_index == 0:
			if territory_id == "administration" and hud != null:
				hud.quick_feed("ADMINISTRATION PA: PLEASE TAKE A NUMBER. NOW SERVING 12.", Color(1.0, 0.84, 0.48))
			var ann: String = str(encounter_data.get("announcement", ""))
			if ann != "":
				taunt = "PRINCIPAL POWERS, LOUDSPEAKER: \"%s\"" % ann
				Audio.sfx("ui_confirm", 0.82, -4.0)
				var ann_voice: String = {"rm101": "principal_1", "computer_lab": "principal_2", "auditorium": "principal_3"}.get(territory_id, "")
				if ann_voice != "":
					Audio.voice(ann_voice)
		hud.show_banner(banner_text, taunt, 2.1, Color(1.0, 0.84, 0.4), boss_wave)
	# Wave chatter: alternate school PA (Principal) and crew barks; every companion
	# wave line has its own matching voice clip, and lines cycle across battles.
	if wave_index >= 1 and hud != null and not boss_wave:
		if (wave_index + abs(int(territory_id.hash()))) % 2 == 0:
			_pa_i = (_pa_i + 1 + abs(int(territory_id.hash())) % 4) % PA_LINES.size()
			hud.quick_feed("PRINCIPAL POWERS, LOUDSPEAKER: \"%s\"" % PA_LINES[_pa_i], Color(0.96, 0.86, 0.68))
			var pid: String = "principal_announce_%d" % (_pa_i + 1)
			if Audio.has_voice(pid):
				Audio.voice(pid)
		elif not active_crew.is_empty():
			var ci: int = (wave_index - 1 + abs(int(territory_id.hash())) % active_crew.size()) % active_crew.size()
			var comp: Dictionary = active_crew[ci]
			var cid: String = str(comp.get("id", ""))
			if cid == _last_bark_crew and active_crew.size() > 1:
				ci = (ci + 1) % active_crew.size()
				comp = active_crew[ci]
				cid = str(comp.get("id", ""))
			_last_bark_crew = cid
			var line: String = Game.crew_moment_line(cid, "wave")
			if line != "":
				hud.quick_feed(line, Color(0.92, 0.94, 0.78))
				var lidx: int = Game.crew_last_index(cid, "wave")
				var vclip: String = cid + "_wave" if lidx == 0 else "%s_wave_%d" % [cid, lidx + 1]
				if not Audio.has_voice(vclip):
					vclip = cid + "_wave"
				if Audio.has_voice(vclip):
					Audio.voice(vclip)
	_crew_wave_tricks()
	if not _banter_done and wave_index >= 1 and active_crew.size() >= 2 and hud != null:
		_banter_done = true
		_crew_banter()
	if hud != null and wave_index >= 1:
		for a in allies:
			if not is_instance_valid(a) or a.get("dead") == true:
				continue
			var an: String = str(a.ally_name)
			if an == "Quiet Samantha":
				hud.quick_feed("QUIET SAMANTHA: \"...\"", Color(0.86, 0.9, 1.0))
				break
			elif an == "Riley Recorder":
				hud.quick_feed("RILEY RECORDER plays the recorder. Several nearby enemies cover their ears.", Color(0.95, 0.88, 0.6))
				for e in get_tree().get_nodes_in_group("enemies"):
					if is_instance_valid(e) and e.get("dead") != true and not bool(e.get("is_leader")) and e.has_method("apply_status"):
						e.apply_status("stun", 1.6, 0.0)
				break
			elif an == "Timmy Two-Lunches":
				hud.quick_feed("TIMMY TWO-LUNCHES stops to eat. Then he eats the other lunch.", Color(0.95, 0.86, 0.62))
				break
			elif an == "Late-Pass Leo":
				hud.quick_feed("LATE-PASS LEO arrives. Twenty seconds late, every time.", Color(0.9, 0.88, 0.8))
				break


func _spawn_group(arch: String, count: int) -> void:
	var positions: Array = _pick_spawn_positions(count)
	for i in range(count):
		var scaled: Dictionary = GameData.archetype_scaled(arch, level)
		var pos: Vector3 = positions[i % positions.size()] + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
		pos = _clamp_inside_arena(pos)
		var ang: float = _spawn_counter * 2.399963 + randf_range(-0.25, 0.25)
		_spawn_counter += 1
		var e: Enemy = _spawn_enemy(scaled, pos, ang)
		e.died.connect(_on_enemy_died)


func _spawn_enemy(scaled: Dictionary, pos: Vector3, slot_angle: float) -> Enemy:
	var e := Enemy.new()
	add_child(e)
	e.setup_enemy(self, scaled, pos, slot_angle)
	return e


func _pick_spawn_positions(count: int) -> Array:
	var pts: Array = arena_info.get("spawn_points", [])
	var out: Array = []
	if pts.is_empty():
		for i in range(count):
			out.append(Vector3(randf_range(arena_bounds.position.x + 2, arena_bounds.end.x - 2), 0, randf_range(arena_bounds.position.y + 2, arena_bounds.end.y - 2)))
		return out
	for attempt in range(5):
		var pool: Array = pts.duplicate()
		pool.shuffle()
		var min_dist: float = 5.5 - attempt * 0.8
		for p in pool:
			if out.size() >= count:
				break
			var pp: Vector3 = p
			if pp.distance_to(player.global_position) < min_dist:
				continue
			var too_close: bool = false
			for o in out:
				if (o as Vector3).distance_to(pp) < 1.5:
					too_close = true
					break
			if too_close:
				continue
			out.append(pp)
		if out.size() >= count:
			break
	if out.is_empty():
		out.append(Vector3(0, 0, 0))
	var guard_i: int = 0
	while out.size() < count and guard_i < count * 8:
		guard_i += 1
		var base_p: Vector3 = pts[out.size() % pts.size()]
		var ang: float = randf() * TAU
		var rad: float = randf_range(0.6, 3.2)
		var cand: Vector3 = base_p + Vector3(cos(ang) * rad, 0, sin(ang) * rad)
		if arena_bounds.grow(-0.8).has_point(Vector2(cand.x, cand.z)):
			out.append(cand)
	while out.size() < count:
		out.append(pts[out.size() % pts.size()] + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0)))
	return out


func _pick_leader_spawn() -> Vector3:
	var pts: Array = arena_info.get("spawn_points", [])
	var best: Vector3 = arena_info.get("center", Vector3.ZERO)
	var best_d: float = -1.0
	for p in pts:
		var pp: Vector3 = p
		var d: float = pp.distance_to(player.global_position)
		if d > best_d:
			best_d = d
			best = pp
	return _clamp_inside_arena(best)


func _clamp_inside_arena(p: Vector3) -> Vector3:
	var b: Rect2 = arena_bounds
	return Vector3(clampf(p.x, b.position.x + 0.9, b.end.x - 0.9), p.y, clampf(p.z, b.position.y + 0.9, b.end.y - 0.9))


func summon_adds(leader, arch: String, count: int) -> void:
	if state != "fighting":
		return
	var center: Vector3 = leader.global_position
	for i in range(count):
		var ang: float = TAU * float(i) / float(max(1, count)) + randf() * 0.5
		var pos: Vector3 = _clamp_inside_arena(center + Vector3(cos(ang) * 2.2, 0, sin(ang) * 2.2))
		var scaled: Dictionary = GameData.archetype_scaled(arch, max(1, level - 1))
		var e: Enemy = _spawn_enemy(scaled, pos, float(_spawn_counter) * 2.399963)
		_spawn_counter += 1
		e.died.connect(_on_enemy_died)
		Fx.burst(self, pos + Vector3(0, 0.4, 0), Color(0.8, 0.45, 1.0), 8, 2.0, 0.25, "fx_spark", 0.45)
	hud.game_message("REINFORCEMENTS!", Color(1.0, 0.7, 0.4))


func enemies_alive() -> int:
	var n: int = get_tree().get_nodes_in_group("enemies").size()
	for g in pending_spawns:
		n += int(g.get("count", 0))
	return n


# ------------------------------------------------------------------ danger zones
func add_danger_zone(z: Dictionary) -> void:
	danger_zones.append(z)


func remove_zones_from(source) -> void:
	var kept: Array = []
	for z in danger_zones:
		if z.get("source") != source:
			kept.append(z)
	danger_zones = kept


func danger_escape_dir(pos: Vector3) -> Vector3:
	var esc := Vector3.ZERO
	var p := Vector3(pos.x, 0, pos.z)
	for z in danger_zones:
		if float(z.get("until", 0.0)) < battle_time:
			continue
		var rad: float = float(z.get("radius", 2.0)) + 1.0
		if str(z.get("kind", "circle")) == "circle":
			var c: Vector3 = z.get("pos", Vector3.ZERO)
			var d: Vector3 = p - Vector3(c.x, 0, c.z)
			var dl: float = d.length()
			if dl < rad:
				var away: Vector3 = d.normalized() if dl > 0.05 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
				esc += away * (rad - dl + 0.5)
		elif str(z.get("kind", "")) == "lane":
			var a: Vector3 = z.get("from", Vector3.ZERO)
			var b: Vector3 = z.get("to", Vector3.ZERO)
			var a2 := Vector3(a.x, 0, a.z)
			var b2 := Vector3(b.x, 0, b.z)
			var closest: Vector3 = Geometry3D.get_closest_point_to_segment(p, a2, b2)
			var d2: Vector3 = p - closest
			var dl2: float = d2.length()
			if dl2 < rad:
				var side: Vector3 = (b2 - a2).normalized().cross(Vector3.UP)
				if side.dot(d2) < 0.0:
					side = -side
				if dl2 > 0.05:
					side = (side * 0.75 + d2.normalized() * 0.5).normalized()
				esc += side * (rad - dl2 + 1.2)
	return esc


# ------------------------------------------------------------------ combat hooks
func register_player_hit() -> void:
	combo_count += 1
	combo_timer = 2.4
	combo_best = maxi(combo_best, combo_count)
	if hud != null:
		hud.combo_pop = 0.35


func register_combo_hit() -> void:
	pass


func try_collect_nearest(pl) -> void:
	var best: LootPickup = null
	var best_d: float = 3.6
	for lp in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(lp) or lp.collected:
			continue
		var d: float = lp.global_position.distance_to(pl.global_position)
		if d < best_d:
			best_d = d
			best = lp
	if best != null:
		best.collect(true)


func get_nearest_loot_prompt() -> Dictionary:
	if player == null or player.dead:
		return {}
	var best: LootPickup = null
	var best_d: float = 3.2
	for lp in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(lp) or lp.collected:
			continue
		if lp.is_money:
			continue
		var d: float = lp.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = lp
	if best == null:
		return {}
	var it: Dictionary = best.item
	var rname: String = str(GameData.rarity(str(it.get("rarity", "common"))).get("name", "Common")).to_upper()
	return {"text": "[E] PICK UP  %s  [%s]" % [str(it.get("name", "Item")), rname], "color": GameData.rarity_color(str(it.get("rarity", "common")))}


func get_objective_point() -> Vector3:
	if is_instance_valid(leader_node) and not leader_node.dead:
		return leader_node.global_position
	return arena_info.get("center", Vector3.ZERO)


# ------------------------------------------------------------------ enemy death / loot / xp
func _on_enemy_died(e) -> void:
	if state == "won" or state == "lost":
		return
	if e == _dex_mark:
		_dex_mark = null
		if hud != null:
			hud.quick_feed("DEX: Crossed out. That's one name off the list.", Color(0.95, 0.86, 0.6))
	kills += 1
	var stats: Dictionary = e.stats
	var pos: Vector3 = e.global_position
	var luck: float = float(player.stats.get("loot_luck", 0.0)) if is_instance_valid(player) else 0.0
	var reward: Dictionary = territory.get("reward", {})
	# XP per kill (scaled by gear/territory bonuses inside Game.gain_xp)
	var kill_xp: float = float(stats.get("xp", 10))
	if is_instance_valid(player) and str(player.stats.get("weapon_trait", "")) == "scholar":
		kill_xp *= 1.15
	var xr = Game.gain_xp(kill_xp)
	xp_gained += int(xr.get("gained", 0))
	# money always drops a little; victory sweeps the rest up
	var money_range: Array = stats.get("money", [1, 3])
	var amount: int = randi_range(int(money_range[0]), int(money_range[1]))
	if amount > 0:
		_spawn_money(amount, pos + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)))
	# equipment loot
	if e.is_leader:
		leader_killed = true
		var min_r: String = str(reward.get("guaranteed_rarity", "rare"))
		var ilvl: int = clamp(level + 1, 1, 14)
		var it: Dictionary = GameData.roll_item(ilvl, {"min_rarity": min_r, "grade": grade, "luck": luck + 0.35})
		_spawn_drop(it, pos + Vector3(0, 0, 0.5))
		# extra pocket money burst + a second chance roll
		_spawn_money(int(money_range[1]), pos + Vector3(0.6, 0, -0.4))
		if randf() < 0.45 + luck:
			var it2: Dictionary = GameData.roll_item(ilvl, {"min_rarity": "uncommon", "grade": grade, "luck": luck + 0.2})
			_spawn_drop(it2, pos + Vector3(-0.7, 0, 0.2))
		Fx.ring(self, pos, 5.0, Color(1.0, 0.82, 0.36), 0.7, 0.15)
		add_shake(0.6)
	else:
		var chance: float = float(stats.get("loot_chance", 0.14)) * 0.75 * (1.0 + luck * 1.2)
		if randf() < chance:
			var ilvl2: int = clamp(level + randi_range(-1, 1), 1, 14)
			var it3: Dictionary = GameData.roll_item(ilvl2, {"grade": grade, "luck": luck})
			_spawn_drop(it3, pos + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)))


func _spawn_drop(item: Dictionary, pos: Vector3) -> void:
	var lp := LootPickup.new()
	add_child(lp)
	lp.setup(self, item, 0, _clamp_inside_arena(pos))


func _spawn_money(amount: int, pos: Vector3) -> void:
	if amount <= 0:
		return
	var lp := LootPickup.new()
	add_child(lp)
	lp.setup(self, {}, amount, _clamp_inside_arena(pos))


func on_loot_collected(item: Dictionary, pos: Vector3, _auto: bool) -> void:
	var info: Dictionary = Game.add_item(item, false)
	items_collected.append(item)
	hud.add_loot(item, info)
	Audio.sfx("pickup", 1.0, -2.0)
	Fx.burst(self, pos + Vector3(0, 0.8, 0), GameData.rarity_color(str(item.get("rarity", "common"))), 12, 2.6, 0.24, "fx_spark", 0.5)
	if bool(info.get("upgrade", false)) and not bool(info.get("auto_equipped", false)) and state != "won":
		Fx.text_popup(self, pos + Vector3(0, 2.0, 0), "UPGRADE!", Color(0.55, 1.0, 0.6), 0.0038, 0.9, 0.35)


func on_money_collected(amount: int, _pos: Vector3, _auto: bool) -> void:
	Game.gain_money(amount)
	money_gained += amount
	Audio.sfx("coin", randf_range(0.95, 1.08), -6.0)


func on_ally_down(a) -> void:
	if hud != null:
		var cid: String = str(a.get("crew_id"))
		var line: String = Game.crew_moment_line(cid, "ko") if cid != "" else ""
		if line != "":
			hud.quick_feed("%s  (back in %ds)" % [line, int(Ally.DOWN_TIME)], Color(0.72, 0.9, 1.0))
		else:
			hud.quick_feed("%s is down!  Back up in %d seconds." % [str(a.ally_name), int(Ally.DOWN_TIME)], Color(0.62, 0.88, 1.0))
	Audio.sfx("enemy_down", 1.05, -9.0)


func _on_level_up(new_level: int) -> void:
	levels_gained += 1
	if hud != null:
		hud.game_message("LEVEL %d!  +2 ATTRIBUTE POINTS  [TAB]" % new_level, Color(1.0, 0.86, 0.4))
	if is_instance_valid(player):
		Fx.level_up(self, player.global_position)
	Audio.sfx("levelup", 1.0, 0.0)


func on_player_died() -> void:
	if state == "lost" or state == "won":
		return
	_begin_defeat()


func _begin_defeat() -> void:
	if _ending_started:
		return
	_ending_started = true
	state = "lost"
	Engine.time_scale = 1.0
	_hitstop_token += 1
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	Audio.sfx("defeat", 1.0, 0.0)
	Audio.stop_music(0.5)
	Game.record_battle_stats(kills, damage_dealt, true)
	Game.add_playtime(elapsed)
	Game.save_game()
	var summary := {"territory_id": territory_id, "name": str(territory.get("name", "")), "kills": kills, "time": elapsed, "level": Game.level()}
	await get_tree().create_timer(1.25, true, false, true).timeout
	if is_inside_tree():
		battle_lost.emit(summary)


# ------------------------------------------------------------------ victory / rewards
func _victory() -> void:
	if state == "won" or _ending_started:
		return
	_ending_started = true
	state = "won"
	control_pct = 1.0
	Engine.time_scale = 1.0
	_hitstop_token += 1
	# sweep up any loot the player didn't grab (no roubles left behind on the floor)
	var leftovers: Array = get_tree().get_nodes_in_group("loot").duplicate()
	for lp in leftovers:
		if is_instance_valid(lp) and not lp.collected:
			lp.collect(true)
	Audio.sfx("victory", 1.0, -1.0)
	await get_tree().create_timer(0.45, true, false, true).timeout
	if not is_inside_tree():
		return
	Audio.sfx("capture", 0.9, -3.0)
	Audio.sfx("crowd", 1.0, -8.0)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	var reward: Dictionary = territory.get("reward", {})
	var was_owned: bool = Game.is_owned(territory_id)
	# capture first so attribute-point bonuses and chapter state are up to date
	var cap: Dictionary = Game.capture_territory(territory_id)
	var first_clear: bool = bool(cap.get("first_clear", not was_owned))
	var newly_captured: bool = bool(cap.get("new", not was_owned))

	var reward_xp_cfg: float = float(reward.get("xp", 100))
	var reward_money_cfg: int = int(reward.get("money", 20))
	var bonus_xp: float = reward_xp_cfg if first_clear else reward_xp_cfg * 0.35
	var bonus_money: int = reward_money_cfg if first_clear else int(round(float(reward_money_cfg) * 0.35))
	var xr = Game.gain_xp(bonus_xp)
	xp_gained += int(xr.get("gained", 0))
	Game.gain_money(bonus_money)
	money_gained += bonus_money

	# victory reward item
	var ilvl: int = int(reward.get("item_level", level + 1))
	var reward_item: Dictionary = {}
	var reward_info: Dictionary = {}
	if first_clear:
		reward_item = GameData.roll_item(ilvl, {"min_rarity": str(reward.get("guaranteed_rarity", "uncommon")), "grade": grade, "luck": float(player.stats.get("loot_luck", 0.0)) + 0.25})
	else:
		reward_item = GameData.roll_item(max(ilvl, level + 1), {"min_rarity": "uncommon", "grade": grade, "luck": float(player.stats.get("loot_luck", 0.0))})
	if not reward_item.is_empty():
		reward_info = Game.add_item(reward_item, false)
		items_collected.append(reward_item)

	var chapter_unlocked: Dictionary = {}
	if newly_captured:
		var g: Dictionary = GameData.grade(grade)
		var prog: Array = Game.grade_progress(grade)
		if grade > 1 and int(prog[0]) >= 1 and not Game.get_flag("chapter_seen_%d" % grade, false):
			chapter_unlocked = g

	Game.record_battle_stats(kills, damage_dealt, false)
	Game.add_playtime(elapsed)
	# ---- stage rank (S/A/B/C): speed + damage taken, war weighted for length
	var dmg_taken: float = player.damage_taken if player != null and is_instance_valid(player) else 0.0
	var max_hp_p: float = maxf(1.0, float(player.max_hp)) if player != null and is_instance_valid(player) else 1.0
	var dmg_ratio: float = dmg_taken / max_hp_p
	var t_key: float = elapsed / (2.6 if war_mode else 1.0)
	var rank: String = "C"
	if dmg_ratio <= 0.15 and t_key <= 75.0:
		rank = "S"
	elif dmg_ratio <= 0.35 and t_key <= 130.0:
		rank = "A"
	elif dmg_ratio <= 0.70:
		rank = "B"
	var rank_improved: bool = Game.record_rank(territory_id, rank, modifier)
	var time_improved: bool = Game.record_time(territory_id, elapsed)
	var route_name_c: String = str(territory.get("route_name", ""))
	var route_cleared: bool = bool(territory.get("route_final", false)) and str(territory.get("route_id", "")) != ""
	if route_cleared:
		Game.mark_route_clear(str(territory.get("route_id", "")))
	Game.save_game()

	var summary := {
		"territory_id": territory_id, "name": str(territory.get("name", "")), "subtitle": str(territory.get("subtitle", "")),
		"first_clear": first_clear, "newly_captured": newly_captured,
		"was_owned": was_owned,
		"xp": xp_gained, "reward_xp_cfg": int(reward_xp_cfg), "money": money_gained, "reward_money_cfg": reward_money_cfg,
		"kills": kills, "time": elapsed, "combo_best": combo_best, "levels_gained": levels_gained,
		"level": Game.level(), "reward_item": reward_item, "reward_info": reward_info,
		"items": items_collected.duplicate(), "bonus_text": str(cap.get("bonus_text", "")),
		"chapter": chapter_unlocked, "victory_line": str(VICTORY_LINES.get(territory_id, "Another corner of Pinecrest belongs to you.")),
		"campaign_complete": Game.campaign_complete(), "allies": allies.size(),
		"rank": rank, "best_rank": Game.best_rank(territory_id, modifier), "rank_improved": rank_improved,
		"damage_taken": dmg_taken, "modifier": modifier, "modifier_label": Game.modifier_label(),
		"best_time": Game.best_time(territory_id), "time_improved": time_improved,
		"route_cleared": route_cleared, "route_name": route_name_c
	}
	battle_won.emit(summary)


func get_quick_status() -> Dictionary:
	return {"state": state, "wave": wave_index + 1, "waves": wave_count, "kills": kills, "enemies": enemies_alive(), "hp": player.hp if is_instance_valid(player) else 0.0, "time": battle_time}


# ====================================================================== WAR MODE
func _base_world_pos(bd: Dictionary) -> Vector3:
	var xf: float = float(bd.get("x", 0.0))
	var zf: float = float(bd.get("z", 0.0))
	var bx: float = arena_bounds.position.x + arena_bounds.size.x * (xf * 0.5 + 0.5)
	var bz: float = arena_bounds.position.y + arena_bounds.size.y * (zf * 0.5 + 0.5)
	return Vector3(bx, 0.02, bz)


func _base_radius() -> float:
	var a: float = minf(arena_bounds.size.x, arena_bounds.size.y)
	return clampf(a * 0.095, 4.5, 11.0)


func _make_base_marker(base: Dictionary) -> void:
	var col: Color = Color(0.32, 0.62, 1.0) if str(base.owner) == "player" else Color(0.92, 0.3, 0.28)
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = float(base.radius) - 0.22
	tm.outer_radius = float(base.radius)
	tm.rings = 32
	tm.ring_segments = 6
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.85
	mi.material_override = mat
	add_child(mi)
	mi.global_position = base.pos + Vector3(0, 0.09, 0)
	mi.scale.y = 0.25
	var pr := MeshInstance3D.new()
	var prm := TorusMesh.new()
	prm.inner_radius = float(base.radius) * 0.72
	prm.outer_radius = float(base.radius) * 0.80
	prm.rings = 28
	prm.ring_segments = 6
	pr.mesh = prm
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(1.0, 0.86, 0.36, 0.0)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pr.material_override = pmat
	pr.visible = false
	add_child(pr)
	pr.global_position = base.pos + Vector3(0, 0.12, 0)
	pr.scale.y = 0.2
	var lb := Label3D.new()
	lb.text = str(base.name).to_upper()
	lb.font_size = 42
	lb.pixel_size = 0.013
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.modulate = Color(1.0, 0.96, 0.86)
	lb.outline_modulate = Color(0.02, 0.02, 0.06)
	lb.outline_size = 10
	add_child(lb)
	lb.global_position = base.pos + Vector3(0, 3.1, 0)
	war_markers.append({"mesh": mi, "label": lb, "base": base, "pressure": pr})


func _recolor_base(base: Dictionary) -> void:
	for m in war_markers:
		if m.base == base:
			var col: Color = Color(0.32, 0.62, 1.0) if str(base.owner) == "player" else Color(0.92, 0.3, 0.28)
			if float(base.capture_prog) > 0.02:
				col = col.lerp(Color(1.0, 0.86, 0.36), clampf(float(base.capture_prog), 0.0, 1.0))
			var mat: StandardMaterial3D = m.mesh.material_override
			mat.albedo_color = Color(col.r, col.g, col.b, 0.85)
			var prn = m.get("pressure")
			if prn != null:
				var prog: float = clampf(float(base.capture_prog), 0.0, 1.0)
				prn.visible = prog > 0.02
				if prog > 0.02:
					var pmat: StandardMaterial3D = prn.material_override
					pmat.albedo_color = Color(1.0, 0.86 - 0.4 * prog, 0.36, 0.35 + 0.5 * prog)
					prn.scale = Vector3.ONE * (1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.012 * prog) + 0.15 * prog)
					prn.scale.y = 0.2
			return


func _start_war() -> void:
	state = "war"
	war_bases.clear()
	war_markers.clear()
	war_enemy_cap = int(encounter_data.get("war_enemy_cap", 165))
	war_ally_cap = int(encounter_data.get("war_ally_cap", 70))
	var rad: float = _base_radius()
	var defs: Array = encounter_data.get("bases", [])
	for i in defs.size():
		var bd: Dictionary = defs[i]
		var base: Dictionary = {
			"name": str(bd.get("name", "BASE")),
			"pos": _base_world_pos(bd),
			"radius": rad,
			"owner": str(bd.get("owner", "enemy")),
			"captain_id": str(bd.get("captain", "")),
			"captain_node": null,
			"capture_prog": 0.0,
			"home": bool(bd.get("home", false)),
			"is_hq": bool(bd.get("hq", false)),
			"index": i,
		}
		war_bases.append(base)
		_make_base_marker(base)
		if base.captain_id != "":
			var scaled: Dictionary = GameData.leader_scaled(base.captain_id, level)
			var cpos: Vector3 = base.pos + Vector3(1.8 if i % 2 == 0 else -1.8, 0.02, 1.0)
			var cap = _spawn_enemy(scaled, cpos, float(i) * 1.1)
			cap.died.connect(_on_war_captain_died.bind(i))
			base.captain_node = cap
			if base.is_hq:
				leader_data = scaled
				leader_node = cap
	war_gates.clear()
	_war_rally_used = false
	_phase2_done.clear()
	# lane gates closed until their base is captured by the player
	for gd in encounter_data.get("gates", []):
		var gw: float = float(gd.get("w", 4.0))
		var gd2: float = float(gd.get("d", 4.0))
		var gh: float = float(gd.get("h", 3.4))
		if bool(gd.get("player_only", true)) and _owned_count("player") == 0:
			pass
		var gb := StaticBody3D.new()
		gb.collision_layer = 1
		gb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(gw, gh, gd2)
		cs.shape = bs
		gb.add_child(cs)
		var gm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(gw, gh, gd2)
		gm.mesh = bm
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(0.86, 0.36, 0.28, 0.9)
		gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.material_override = gmat
		gb.add_child(gm)
		add_child(gb)
		gb.global_position = Vector3(float(gd.get("x", 0.0)), gh * 0.5, float(gd.get("z", 0.0)))
		war_gates.append({"base": str(gd.get("base", "")), "node": gb, "name": str(gd.get("name", "SHORTCUT"))})
	war_spawn_t = 0.3
	war_ally_spawn_t = 0.2
	war_momentum = 0.0
	war_frontline_name = ""
	hq_unlocked = false
	wave_index = 0
	wave_count = war_bases.size()
	var ann: String = str(encounter_data.get("announcement", ""))
	hud.show_banner("WHOLE-SCHOOL WAR", ann if ann != "" else "Take the bases. Take the school.", 3.8, Color(1.0, 0.82, 0.36), false)
	Audio.sfx("ui_confirm", 1.0, -3.0)
	if Audio.has_voice("principal_3"):
		Audio.voice("principal_3")
	# starting allied squads
	for k in range(2):
		_spawn_war_crowd("ally", "ally", _random_owned_base("player"))


func _spawn_war_crowd(team: String, model: String, from_pos: Vector3) -> void:
	var u := CrowdUnit.new()
	add_child(u)
	var off := Vector3(randf_range(-3.2, 3.2), 0.06, randf_range(-3.2, 3.2))
	u.setup(self, team, model, Vector3(from_pos.x + off.x, 0.08, from_pos.z + off.z), level)


func _random_owned_base(owner: String) -> Vector3:
	var pool: Array = []
	for b in war_bases:
		if str(b.owner) == owner:
			pool.append(b.pos)
	if pool.is_empty():
		return arena_info.get("center", Vector3.ZERO)
	return pool[randi() % pool.size()]


func _nearest_base_of_owner(owner: String, from_pos: Vector3) -> Vector3:
	var best: Vector3 = arena_info.get("center", Vector3.ZERO)
	var best_d: float = 1e9
	for b in war_bases:
		if str(b.owner) == owner:
			var d: float = from_pos.distance_squared_to(b.pos)
			if d < best_d:
				best_d = d
				best = b.pos
	return best


func war_march_point(team: String, from_pos: Vector3) -> Vector3:
	if war_bases.is_empty():
		return arena_info.get("center", Vector3.ZERO)
	if team == "ally":
		var target_owner: String = "enemy"
		var p: Vector3 = _nearest_base_of_owner(target_owner, from_pos)
		# if the enemy has no bases left, go to the HQ principal
		if is_instance_valid(leader_node) and not leader_node.dead:
			return leader_node.global_position
		return p
	else:
		return _weakest_player_base()


func _weakest_player_base() -> Vector3:
	var best: Vector3 = arena_info.get("center", Vector3.ZERO)
	var best_d: float = 1e9
	for b in war_bases:
		if str(b.owner) != "player":
			continue
		var guards: float = float(_count_near("ally", b.pos, float(b.radius) * 2.0)) + float(_count_near("enemy", b.pos, float(b.radius) * 2.0)) * 0.8
		if guards < best_d:
			best_d = guards
			best = b.pos
	return best


func _owned_count(owner: String) -> int:
	var n: int = 0
	for b in war_bases:
		if str(b.owner) == owner:
			n += 1
	return n


func _count_near(team: String, pos: Vector3, radius: float) -> int:
	var n: int = 0
	var grp: String = "allies" if team == "ally" else "enemies"
	var r2: float = radius * radius
	for a in get_tree().get_nodes_in_group(grp):
		if not is_instance_valid(a) or a.get("dead") == true or a.get("downed") == true:
			continue
		if not (a is CrowdUnit):
			continue
		var dx: float = a.global_position.x - pos.x
		var dz: float = a.global_position.z - pos.z
		if dx * dx + dz * dz <= r2:
			n += 1
	return n


func _war_update(delta: float) -> void:
	if state != "war":
		return
	war_spawn_t -= delta
	war_ally_spawn_t -= delta
	war_capture_t -= delta
	var enemy_grp: Array = get_tree().get_nodes_in_group("enemies")
	var ally_grp: Array = get_tree().get_nodes_in_group("allies")
	var crowd_enemy: int = 0
	var crowd_ally: int = 0
	for e in enemy_grp:
		if is_instance_valid(e) and e is CrowdUnit and not e.dead:
			crowd_enemy += 1
	for a in ally_grp:
		if is_instance_valid(a) and a is CrowdUnit and not a.dead:
			crowd_ally += 1
	# Push & pull: bases ARE your army. Every held base feeds soldiers; live captains bolster theirs.
	var eb: int = _owned_count("enemy")
	var pb0: int = _owned_count("player")
	var live_caps: int = 0
	for b in war_bases:
		if str(b.owner) == "enemy" and is_instance_valid(b.captain_node) and not b.captain_node.dead:
			live_caps += 1
	var e_cap: int = mini(110, 20 + 12 * eb + 5 * live_caps)
	var a_cap: int = mini(120, 42 + 15 * pb0)
	if war_spawn_t <= 0.0:
		war_spawn_t = 0.30 if eb >= 3 else 0.38
		if enemy_grp.size() < e_cap:
			var models: Array = ["hall_monitor", "hall_monitor", "hall_monitor", "bully", "dodgeballer", "prefect"]
			for k in range(2):
				if enemy_grp.size() + k >= e_cap:
					break
				var fromp: Vector3 = _random_owned_base("enemy")
				_spawn_war_crowd("enemy", str(models[randi() % models.size()]), fromp)
	if war_ally_spawn_t <= 0.0:
		war_ally_spawn_t = 0.16 if pb0 >= 2 else 0.20
		if ally_grp.size() < a_cap:
			for k in range(3):
				if ally_grp.size() + k >= a_cap:
					break
				_spawn_war_crowd("ally", "ally", _random_owned_base("player"))
	# base capture / defence (do the geometry checks ~5x/sec)
	if war_capture_t <= 0.0:
		war_capture_t = 0.2
		for b in war_bases:
			if b.is_hq and b.owner == "enemy" and is_instance_valid(b.captain_node) and not b.captain_node.dead:
				continue
			var p_in: bool = is_instance_valid(player) and not player.dead and player.global_position.distance_to(b.pos) <= float(b.radius)
			var a_n: int = _count_near("ally", b.pos, float(b.radius))
			var e_n: int = _count_near("enemy", b.pos, float(b.radius))
			if b.owner == "enemy":
				if hq_unlocked or (is_instance_valid(b.captain_node) and not b.captain_node.dead):
					continue
				var pressure: float = (1.5 if p_in else 0.0) + a_n * 0.55 - e_n * 0.55
				if pressure > 0.0:
					b.capture_prog = float(b.capture_prog) + 0.2 * (0.5 + pressure * 0.22)
				else:
					b.capture_prog = maxf(0.0, float(b.capture_prog) - 0.2 * 0.06)
				if float(b.capture_prog) >= 1.0:
					_capture_base(b, "player")
				_recolor_base(b)
			elif str(b.owner) == "player" and not bool(b.get("home", false)) and not hq_unlocked:
				var pressure2: float = e_n * 0.55 - (1.2 if p_in else 0.0) - a_n * 0.5
				if pressure2 > 0.0:
					b.capture_prog = float(b.capture_prog) + 0.2 * minf(0.10, pressure2 * 0.03)
				else:
					b.capture_prog = maxf(0.0, float(b.capture_prog) - 0.2 * 0.25)
				if float(b.capture_prog) >= 1.0:
					_capture_base(b, "enemy")
				_recolor_base(b)
	# 2-phase captains: at half HP they rally their base with extra crowd.
	for b in war_bases:
		var cap = b.get("captain_node")
		if is_instance_valid(cap) and not cap.dead and float(cap.hp) <= float(cap.max_hp) * 0.5 and not _phase2_done.has(str(b.name)):
			_phase2_done[str(b.name)] = true
			cap.attack_scale *= 1.22
			cap.cooldown_t = 0.0
			var cmodel: String = "prefect" if str(b.owner) == "enemy" else "ally"
			for k in range(3):
				_spawn_war_crowd("ally" if str(b.owner) == "player" else "enemy", "ally" if str(b.owner) == "player" else cmodel, b.pos)
			hud.show_banner("CAPTAIN PHASE 2", "%s is digging in!" % str(cap.display_name).to_upper() if "display_name" in cap else "%s is digging in!" % str(b.name), 1.8, Color(1.0, 0.72, 0.35), false)
			var capvid: String = "boss_%s_2" % str(b.get("captain_id", ""))
			if capvid != "boss__2" and Audio.has_voice(capvid):
				Audio.voice(capvid)
	# Enemy last stand: when the player holds 4+ bases, HQ throws a rally wave once.
	if not _war_rally_used and pb0 >= 4:
		_war_rally_used = true
		var hq: Vector3 = arena_info.get("center", Vector3.ZERO)
		for b in war_bases:
			if str(b.owner) == "enemy":
				hq = b.pos
				if bool(b.get("is_hq", false)):
					break
		for k in range(8):
			_spawn_war_crowd("enemy", ["bully", "prefect", "dodgeballer"][k % 3], hq)
		hud.show_banner("ENEMY RALLY", "They are not going quietly — HOLD THE LINE!", 2.6, Color(1.0, 0.42, 0.34), false)
		war_momentum = clampf(war_momentum - 0.12, -1.0, 1.0)
	# Momentum follows base balance and swings on captures; frontline = most contested base.
	var balance: float = clampf(float(pb0 - _owned_count("enemy")) / float(max(1, war_bases.size() - 1)), -1.0, 1.0)
	war_momentum = move_toward(war_momentum, balance, delta * 0.28)
	war_momentum = clampf(war_momentum, -1.0, 1.0)
	var best_score: float = -1.0
	var fl_name: String = ""
	for b in war_bases:
		var contested: float = float(b.capture_prog) * 2.0 + 0.15 * float(_count_near("enemy", b.pos, float(b.radius) * 1.6) + _count_near("ally", b.pos, float(b.radius) * 1.6))
		if contested > best_score:
			best_score = contested
			fl_name = str(b.name)
	war_frontline_name = fl_name
	var pb: int = pb0
	wave_index = pb
	control_pct = clampf((war_momentum + 1.0) * 0.5, 0.0, 0.99)
	# Principal is untouchable until the other bases are taken; holding 5 bases at once
	# locks the map in "final showdown" mode so the finish can't yo-yo back out of reach.
	if is_instance_valid(leader_node) and not leader_node.dead:
		var need: int = war_bases.size() - 1
		if not hq_unlocked and pb >= need:
			hq_unlocked = true
			hud.show_banner("PRINCIPAL EXPOSED", "The school is yours to take — DEFEAT PRINCIPAL POWERS!", 2.8, Color(1.0, 0.86, 0.36), true)
			Audio.sfx("ui_confirm", 1.15, -2.0)
		if not hq_unlocked:
			leader_node.invuln_t = maxf(leader_node.invuln_t, 0.25)
		elif leader_node.invuln_t > 0.0 and leader_node.invuln_t < 0.3:
			leader_node.invuln_t = 0.0
	if leader_killed and not _ending_started:
		_victory()


func _capture_base(b: Dictionary, new_owner: String) -> void:
	b.owner = new_owner
	b.capture_prog = 0.0
	_recolor_base(b)
	var col: Color = Color(0.45, 0.75, 1.0) if new_owner == "player" else Color(1.0, 0.45, 0.4)
	if new_owner == "player":
		war_momentum = clampf(war_momentum + 0.32, -1.0, 1.0)
		# Taking ground is a second wind: rally the New Kid and nearby allies.
		if is_instance_valid(player) and not player.dead:
			player.hp = minf(float(player.max_hp), float(player.hp) + float(player.max_hp) * 0.18)
			Fx.text_popup(self, player.global_position + Vector3(0, 1.8, 0), "+SECOND WIND", Color(0.7, 0.96, 0.7), 0.004, 1.1, 0.22)
		for gi in range(war_gates.size() - 1, -1, -1):
			var g = war_gates[gi]
			if str(g.base) != "" and str(g.base) != "all" and not war_bases.any(func(bb): return str(bb.name) == str(g.base) and str(bb.owner) == "player"):
				continue
			if is_instance_valid(g.node):
				g.node.queue_free()
			war_gates.remove_at(gi)
			hud.show_banner("SHORTCUT OPEN", "%s gate unlocked by %s!" % [str(g.name), str(b.name)], 2.0, Color(0.55, 0.9, 0.75), false)
		for k in range(5):
			_spawn_war_crowd("ally", "ally", b.pos)
		# enemy line breaks: nearby enemy crowd takes panic damage and gets knocked back
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e is CrowdUnit and not e.dead and e.global_position.distance_to(b.pos) <= float(b.radius) * 1.9:
				e.take_damage(e.max_hp * 0.22, b.pos, 4.0, {"stun": 0.3})
		hud.show_banner("BASE CAPTURED", "%s joins the coup — the enemy line breaks!" % str(b.name), 2.2, col, false)
		Audio.sfx("ui_confirm", 1.0, -4.0)
	else:
		war_momentum = clampf(war_momentum - 0.32, -1.0, 1.0)
		for k in range(4):
			var models: Array = ["hall_monitor", "bully"]
			_spawn_war_crowd("enemy", str(models[randi() % models.size()]), b.pos)
		hud.show_banner("BASE LOST", "%s is back under school control — hold the line!" % str(b.name), 2.2, col, false)
		Audio.sfx("ui_back", 0.8, -5.0)


func _on_war_captain_died(_e, base_idx: int) -> void:
	if base_idx < 0 or base_idx >= war_bases.size():
		return
	var b: Dictionary = war_bases[base_idx]
	b.captain_node = null
	b.capture_prog = 0.55
	# Captain down: an allied squad rushes in to hold the ring so the capture
	# actually swings instead of resetting while everyone chases the next crowd.
	if str(b.owner) == "enemy" and not bool(b.is_hq):
		for k in range(6):
			_spawn_war_crowd("ally", "ally", b.pos)
	kills += 3
	var xr = Game.gain_xp(90.0)
	xp_gained += int(xr.get("gained", 0))
	if b.is_hq:
		leader_killed = true
		kills += 5
		hud.show_banner("PRINCIPAL POWERS IS DOWN", "School's out.", 2.6, Color(1.0, 0.86, 0.42), true)
		Audio.sfx("leader_down", 0.9, -2.0)
	else:
		hud.show_banner("CAPTAIN DOWN", "%s can be taken!" % str(b.name), 2.2, Color(1.0, 0.84, 0.4), false)
		Audio.sfx("enemy_down", 0.9, -5.0)
		Fx.ring(self, b.pos, float(b.radius), Color(1.0, 0.85, 0.4), 0.45, 0.3)


func war_crowd_death(unit) -> void:
	if state != "war":
		return
	kills += 1
	var xr = Game.gain_xp(2.5)
	xp_gained += int(xr.get("gained", 0))
	if randf() < 0.08 and is_instance_valid(player):
		var gain: int = 1 + randi() % 2
		Game.gain_money(gain)
		hud.quick_feed("+$%d" % gain, Color(0.96, 0.86, 0.45))


# ====================================================================== CREW TRICKS / GAGS
func _crew_active(id: String) -> bool:
	for c in active_crew:
		if str(c.get("id", "")) == id:
			return true
	return false


func _crew_wave_tricks() -> void:
	if hud == null or war_mode:
		return
	var es: Array = get_tree().get_nodes_in_group("enemies")
	var regs: Array = []
	for e in es:
		if is_instance_valid(e) and e.get("dead") != true and not bool(e.get("is_leader")):
			regs.append(e)
	regs.shuffle()
	var idx: int = 0
	# Priscilla serves paperwork; one kid stops to fill out Form 12-B.
	if _crew_active("priscilla") and idx < regs.size():
		var pe = regs[idx]
		idx += 1
		if pe.has_method("apply_status"):
			pe.apply_status("stun", 3.0, 0.0)
		Fx.text_popup(self, pe.head_pos() + Vector3(0, 0.5, 0), "FORM 12-B: SIGN HERE", Color(0.95, 0.88, 0.66), 0.0038, 2.2, 0.2)
		hud.quick_feed("PRISCILLA: Form 12-B, Permission to Have a Recess Incident. Sign here. And here.", Color(0.86, 0.9, 1.0))
	# Sunny draws a mustache; mustached kids take extra damage (+25% "crit").
	if _crew_active("sunny") and idx < regs.size():
		var se = regs[idx]
		idx += 1
		se.vuln_t = 999.0
		se.vuln_amt = maxf(float(se.vuln_amt), 0.25)
		Fx.text_popup(self, se.head_pos() + Vector3(0, 0.5, 0), "MUSTACHE: +25% CRIT", Color(1.0, 0.8, 0.55), 0.0038, 2.2, 0.2)
		hud.quick_feed("SUNNY: There. Now he has a past.", Color(0.98, 0.86, 0.72))
	# Dex picks one name in the binder and marks them for the whole squad.
	if _crew_active("dex") and idx < regs.size():
		var de = regs[idx]
		idx += 1
		_dex_mark = de
		de.vuln_t = 999.0
		de.vuln_amt = maxf(float(de.vuln_amt), 0.30)
		Fx.ring(self, de.global_position, 1.4, Color(1.0, 0.82, 0.4), 0.28, 0.3)
		Fx.text_popup(self, de.head_pos() + Vector3(0, 0.55, 0), "PAGE 41: GUILTY", Color(1.0, 0.82, 0.45), 0.0038, 2.2, 0.2)
		hud.quick_feed("DEX: Page forty-one. Cut in front of me at the water fountain. Twice.", Color(0.96, 0.88, 0.62))
	# Wren wheels in the TV cart once per battle; regular enemies sit down cross-legged.
	if _crew_active("wren") and not _wren_used and wave_index >= 1:
		_wren_used = true
		for e in regs:
			if e.has_method("apply_status"):
				e.apply_status("stun", 2.5, 0.0)
		hud.show_banner("WREN: MOVIE DAY", "The TV cart rolls in. Every regular enemy sits down cross-legged to watch.", 2.8, Color(0.55, 0.9, 0.95), false)
		Audio.sfx("crowd", 0.85, -3.0)
		if Audio.has_voice("wren_wave"):
			Audio.voice("wren_wave")
	# Tank flattens a wave, then apologizes and tucks everyone in (+10% squad HP).
	if _crew_active("tank") and wave_index >= 1:
		if player != null and is_instance_valid(player) and not player.dead:
			player.hp = minf(float(player.max_hp), float(player.hp) + float(player.max_hp) * 0.10)
		for a in get_tree().get_nodes_in_group("allies"):
			if is_instance_valid(a) and a.get("downed") != true and a.get("hp") != null:
				a.hp = minf(float(a.get("max_hp")), float(a.get("hp")) + float(a.get("max_hp")) * 0.10)
		hud.quick_feed("TANK: Sorry! Everyone okay? ...Okay. Sorry.", Color(0.95, 0.9, 0.72))
		if not _tank_voiced and Audio.has_voice("tank_wave"):
			_tank_voiced = true
			Audio.voice("tank_wave")


func _tick_battle_gags(delta: float) -> void:
	# Literal extras (punch-up leftovers): one-shot bits tied to what's actually happening.
	if (state == "fighting" or state == "war") and hud != null:
		if not _intro_surfaced:
			_intro_surfaced = true
			var intro_txt: String = str(encounter_data.get("intro", ""))
			if intro_txt.length() > 90:
				intro_txt = intro_txt.substr(0, 87) + "..."
			if intro_txt != "":
				hud.quick_feed("FIELD NOTE: " + intro_txt, Color(0.78, 0.86, 0.96))
		if not _extras_leo and battle_time > 18.0:
			_extras_leo = true
			hud.quick_feed("LATE-PASS LEO: Sorry I'm late! Bus. Again. Don't ask.", Color(0.92, 0.86, 0.7))
		if not _extras_sam and kills >= 5:
			_extras_sam = true
			hud.quick_feed("QUIET SAMANTHA: \"...\"  (she nods at the KO board)", Color(0.8, 0.8, 0.9))
		if not _extras_riley and state == "fighting" and battle_time > 8.0 and is_instance_valid(leader_node) and not leader_node.dead:
			_extras_riley = true
			hud.quick_feed("RILEY RECORDER: SHHH! Camera rolling! Do you mind?", Color(0.86, 0.9, 0.98))
		if not _extras_timmy and player != null and is_instance_valid(player) and not player.dead and float(player.hp) < float(player.max_hp) * 0.5:
			_extras_timmy = true
			player.hp = minf(float(player.max_hp), float(player.hp) + 12.0)
			player._last_hp = float(player.hp)
			Fx.text_popup(self, player.global_position + Vector3(0, 1.7, 0), "+12  TIM'S LUNCH", Color(0.72, 0.94, 0.62), 0.0042, 1.2, 0.25)
			hud.quick_feed("TIMMY TWO-LUNCHES: *eats your lunch... then a second lunch* +12 HP", Color(0.72, 0.94, 0.62))
	# The Bookworm's library: the whole game drops to a whisper while he's alive.
	var whisper: bool = territory_id == "library" and leader_id == "the_bookworm" and is_instance_valid(leader_node) and not leader_node.dead
	bookworm_whisper_active = whisper
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), -14.0 if whisper else 0.0)
	# Hilda's ladle shockwave: telegraphed ring that must be jumped or dashed through.
	if leader_id == "lunch_lady_hilda" and is_instance_valid(leader_node) and not leader_node.dead and (state == "fighting" or state == "war"):
		_hilda_wave_t -= delta
		if _hilda_wave_t <= 0.0:
			_hilda_wave_t = 6.8
			var wp: Vector3 = leader_node.global_position
			Fx.ring(self, wp + Vector3(0, 0.08, 0), 4.6, Color(1.0, 0.72, 0.32), 0.34, 0.45)
			Fx.ring(self, wp + Vector3(0, 0.08, 0), 4.6, Color(1.0, 0.55, 0.25), 0.22, 0.7)
			Audio.sfx("slam", 0.95, -2.0)
			add_shake(0.3)
			if hud != null:
				hud.quick_feed("LUNCH LADY HILDA: LADLE WAVE!  JUMP IT!", Color(1.0, 0.72, 0.35))
			if player != null and is_instance_valid(player) and not player.dead:
				var dxy: float = Vector2(player.global_position.x - wp.x, player.global_position.z - wp.z).length()
				if dxy <= 4.6 and player.is_on_floor():
					player.take_damage(8.0 + float(level) * 1.05, wp, 3.5, {"stun": 0.15})
	# Milo calls the play-by-play; his talking fills your HYPE bar.
	if _crew_active("milo") and hud != null:
		if player != null and is_instance_valid(player) and not player.dead and (state == "fighting" or state == "war"):
			player.hype = minf(100.0, float(player.hype) + delta * 3.0)
		_milo_tick_t -= delta
		if _milo_tick_t <= 0.0 and (state == "fighting" or state == "war"):
			_milo_tick_t = 11.0
			var lines: Array = [
				"MILO: He's winding up! He's winding up! Somebody stop him — or don't, great content!",
				"MILO: The crowd goes wild! ...The crowd of nine goes wild!",
				"MILO: Look at that form! Terrible form! I love it!",
				"MILO: Somebody get this kid a microphone!",
			]
			_milo_call_i = (_milo_call_i + 1) % lines.size()
			hud.quick_feed(str(lines[_milo_call_i]), Color(0.95, 0.9, 0.7))
			var mcid: String = "milo_call_%d" % (_milo_call_i + 1)
			if Audio.has_voice(mcid) and not Audio.voice_player.playing:
				Audio.voice(mcid, 1.0, -2.0)
	# Admin Admin swaps your light and heavy attacks ("YOUR SETTINGS HAVE BEEN UPDATED").
	if territory_id == "administration" and leader_id == "admin_admin" and is_instance_valid(leader_node) and not leader_node.dead and (state == "fighting" or state == "war") and player != null and is_instance_valid(player):
		_admin_swap_t -= delta
		if _admin_swap_t <= 0.0:
			_admin_swap_t = 11.0
			player.input_swapped_t = 5.0
			leader_node.admin_shield_t = 4.2
			_admin_shield_t = 9.0
			if hud != null:
				hud.quick_feed("ADMIN ADMIN: YOUR SETTINGS HAVE BEEN UPDATED.  (shield up — heavy breaks it)", Color(0.82, 0.9, 1.0))
			Audio.sfx("ui_back", 0.85, -4.0)
	# Boss phase-2 taunt once a boss drops to 22% HP.
	if not _boss_second_voiced and (state == "fighting" or state == "war") and is_instance_valid(leader_node) and not leader_node.dead and float(leader_node.hp) <= float(leader_node.max_hp) * 0.22:
		_boss_second_voiced = true
		var tvid: String = "boss_%s_2" % str(leader_id)
		if Audio.has_voice(tvid) and hud != null:
			hud.quick_feed("%s: \"...\"" % str(leader_data.get("name", "BOSS")).to_upper(), Color(1.0, 0.8, 0.5))
			Audio.voice(tvid)
	# Principal Powers reads your permanent record out loud during his fight.
	_principal_record_t -= delta
	if _principal_record_t <= 0.0 and leader_id == "principal_powers" and is_instance_valid(leader_node) and not leader_node.dead and hud != null:
		_principal_record_t = 11.0
		var ev: Array = Game.recent_events(12)
		if not ev.is_empty():
			var line: String = str(ev[randi() % ev.size()])
			if line.length() > 58:
				line = line.substr(0, 55) + "..."
			hud.quick_feed("PRINCIPAL POWERS: \"Your permanent record says: %s\"" % line, Color(1.0, 0.8, 0.45))


func _crew_banter() -> void:
	var have: Array = []
	for c in active_crew:
		have.append(str(c.get("id", "")))
	var exchanges: Array = [
		{"a": "priscilla", "b": "dex", "la": "PRISCILLA: How many names are in that binder?", "lb": "DEX: This one's just Kevins."},
		{"a": "milo", "b": "priscilla", "la": "MILO: The crowd goes wild!", "lb": "PRISCILLA: There are nine people here, Milo. MILO: The crowd of NINE goes wild!"},
		{"a": "tank", "b": "dex", "la": "TANK: Have you tried forgiving one of them?", "lb": "DEX: I'm putting you in the binder. TANK: That's fair."},
		{"a": "priscilla", "b": "wren", "la": "PRISCILLA: Is that vent approved?", "lb": "WREN: Which vent? PRISCILLA: The one you're in."},
		{"a": "sunny", "b": "tank", "la": "SUNNY: You hit him so beautifully.", "lb": "TANK: I sent his mom a card."},
	]
	var pool: Array = []
	for ex in exchanges:
		if str(ex.a) in have and str(ex.b) in have:
			pool.append(ex)
	if pool.is_empty():
		return
	var pick: Dictionary = pool[randi() % pool.size()]
	hud.quick_feed(str(pick.la), Color(0.92, 0.94, 0.82))
	hud.quick_feed(str(pick.lb), Color(0.82, 0.92, 0.98))
