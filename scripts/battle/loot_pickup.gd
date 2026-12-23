class_name LootPickup
extends Node3D
## Dropped equipment or lunch money. Spins and bobs above a rarity-coloured ring/beam;
## auto-collects when the player walks close, or with E via BattleController.try_collect_nearest.

var battle
var item: Dictionary = {}
var money: int = 0
var collected: bool = false
var age: float = 0.0
var rarity_color: Color = Color(1, 1, 1)
var visual: Node3D
var ring_node: MeshInstance3D
var base_visual_y: float = 0.8
var spin_speed: float = 2.4
var is_money: bool = false


func setup(p_battle, p_item: Dictionary, p_money: int, pos: Vector3) -> void:
	battle = p_battle
	item = p_item
	money = p_money
	is_money = p_item.is_empty() and p_money > 0
	position = Vector3(pos.x, 0.0, pos.z)
	add_to_group("loot")
	if is_money:
		rarity_color = Color(1.0, 0.84, 0.3)
		_build_money()
	else:
		rarity_color = GameData.rarity_color(str(item.get("rarity", "common")))
		_build_item()
	_build_ring()


func _mat_glow(col: Color, additive: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return m


func _build_item() -> void:
	visual = Node3D.new()
	add_child(visual)
	var model_key: String = str(item.get("model", ""))
	if str(item.get("slot", "")) == "weapon":
		if model_key == "":
			model_key = str(GameData.base(str(item.get("base", ""))).get("model", "meterstick"))
		if model_key != "":
			var w: Node3D = Assets.spawn_weapon(model_key)
			w.scale = Vector3.ONE * 0.52
			w.rotation.z = 0.35
			visual.add_child(w)
	else:
		var gem := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.19
		sm.height = 0.44
		sm.radial_segments = 6
		sm.rings = 3
		gem.mesh = sm
		var gm := _mat_glow(Color(rarity_color.r, rarity_color.g, rarity_color.b, 1.0), false)
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gem.material_override = gm
		gem.scale = Vector3(1.0, 1.25, 1.0)
		visual.add_child(gem)
		# small band so gems read as equipment, not a plain ball
		var band := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.16
		tm.outer_radius = 0.215
		tm.rings = 8
		tm.ring_segments = 4
		band.mesh = tm
		band.material_override = _mat_glow(Color(1.0, 0.92, 0.65, 0.9), false)
		band.rotation.x = PI / 2
		visual.add_child(band)
	visual.position.y = base_visual_y
	# light beam
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.012
	cm.bottom_radius = 0.09
	cm.height = 2.6
	cm.radial_segments = 5
	beam.mesh = cm
	beam.material_override = _mat_glow(Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.22))
	beam.position.y = 1.3
	add_child(beam)


func _build_money() -> void:
	visual = Node3D.new()
	add_child(visual)
	for i in range(3):
		var coin := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.085
		cm.bottom_radius = 0.085
		cm.height = 0.028
		cm.radial_segments = 8
		coin.mesh = cm
		coin.material_override = _mat_glow(Color(1.0, 0.82, 0.25, 1.0), false)
		coin.position = Vector3((i - 1) * 0.11, i * 0.035, (i % 2) * 0.07)
		coin.rotation = Vector3(0.28 * i, i * 0.7, 0.35)
		visual.add_child(coin)
	visual.position.y = 0.32
	spin_speed = 1.6


func _build_ring() -> void:
	ring_node = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	ring_node.mesh = q
	var m: StandardMaterial3D = Assets.fx_material("fx_ring", false, false).duplicate()
	m.albedo_color = Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.78)
	ring_node.material_override = m
	ring_node.rotation.x = -PI / 2
	ring_node.position.y = 0.06
	ring_node.scale = Vector3.ONE * (0.5 if is_money else 0.72)
	ring_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring_node)


func _process(delta: float) -> void:
	if collected:
		return
	age += delta
	if visual != null:
		visual.rotation.y += delta * spin_speed
		visual.position.y = base_visual_y + sin(age * 2.6) * 0.075
	if ring_node != null:
		var s: float = (0.5 if is_money else 0.72) + sin(age * 3.0) * 0.05
		ring_node.scale = Vector3.ONE * s
	if age < 0.3:
		return
	if battle == null or not is_instance_valid(battle.player) or battle.player.dead:
		return
	var d: float = global_position.distance_to(battle.player.global_position)
	if d <= (1.75 if is_money else 1.35):
		collect()


func collect(auto: bool = true) -> void:
	if collected:
		return
	collected = true
	var pos: Vector3 = global_position
	Fx.burst(battle, pos + Vector3(0, 0.7, 0), rarity_color, 10, 2.2, 0.2, "fx_spark", 0.45)
	if is_money:
		if battle != null:
			battle.on_money_collected(money, pos, auto)
	else:
		if battle != null:
			battle.on_loot_collected(item, pos, auto)
	queue_free()
