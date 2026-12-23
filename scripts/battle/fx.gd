class_name Fx
extends RefCounted
## Lightweight pooled-ish visual effects built from billboard quads, ground rings and
## Label3D damage numbers. Everything is fire-and-forget (tweens free the nodes).

const GOLD := Color(1.0, 0.84, 0.36)
const CYAN := Color(0.55, 0.95, 1.0)
const RED := Color(1.0, 0.36, 0.28)
const WHITE := Color(1.0, 0.97, 0.9)


static func _billboard(parent: Node, pos: Vector3, tex: String, color: Color, size: float, additive: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mi.mesh = q
	var m: StandardMaterial3D = Assets.fx_material(tex, additive, true).duplicate()
	m.albedo_color = color
	mi.material_override = m
	mi.position = pos
	mi.scale = Vector3.ONE * size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _flat_quad(parent: Node, pos: Vector3, tex: String, color: Color, radius: float, additive: bool = true, plane: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if plane:
		var pm := PlaneMesh.new()
		pm.size = Vector2(2, 2)
		mi.mesh = pm
	else:
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		mi.mesh = q
		mi.rotation.x = -PI / 2
	var m: StandardMaterial3D = Assets.fx_material(tex, additive, false).duplicate()
	m.albedo_color = color
	m.no_depth_test = false
	mi.material_override = m
	mi.position = pos
	mi.scale = Vector3.ONE * radius
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func ring(parent: Node, pos: Vector3, radius: float, color: Color = GOLD, duration: float = 0.35, start: float = 0.25, y: float = 0.07) -> void:
	if not is_instance_valid(parent):
		return
	var rc := Color(color.r, color.g, color.b, 0.8)
	var mi := _flat_quad(parent, Vector3(pos.x, y, pos.z), "fx_ring", rc, radius, false)
	mi.scale = Vector3.ONE * maxf(0.05, radius * start)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius * 1.15, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(mi, "transparency", 1.0, duration).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


static func slash(parent: Node, pos: Vector3, radius: float, color: Color = GOLD, heavy: bool = false) -> void:
	ring(parent, pos, radius, color, 0.26 if heavy else 0.18, 0.35)
	ring(parent, pos, radius * 0.6, Color(1.0, 0.92, 0.72), 0.14, 0.5, 0.08)


static func hit(parent: Node, pos: Vector3, color: Color = Color(1.0, 0.88, 0.5), big: bool = false, crit: bool = false) -> void:
	if not is_instance_valid(parent):
		return
	var s: float = 1.0 if not big else 1.55
	if crit:
		s *= 1.25
	var flash := _billboard(parent, pos, "fx_spark", Color(color.r, color.g, color.b, 0.8), 0.38 * s)
	var tw := flash.create_tween().set_parallel(true)
	tw.tween_property(flash, "scale", Vector3.ONE * 1.0 * s, 0.14).set_ease(Tween.EASE_OUT)
	tw.tween_property(flash, "transparency", 1.0, 0.16)
	tw.chain().tween_callback(flash.queue_free)
	var n: int = 9 if big else 5
	for i in range(n):
		var ang: float = randf() * TAU
		var up: float = randf_range(0.2, 1.0)
		var dir := Vector3(cos(ang), up, sin(ang)).normalized()
		var sp := _billboard(parent, pos, "fx_spark", color.lerp(WHITE, randf() * 0.5), randf_range(0.12, 0.26) * s)
		var dist: float = randf_range(0.7, 1.6) * s
		var tw2 := sp.create_tween().set_parallel(true)
		tw2.tween_property(sp, "position", pos + dir * dist - Vector3(0, 0.25, 0) * (1.0 - up), randf_range(0.2, 0.36)).set_ease(Tween.EASE_OUT)
		tw2.tween_property(sp, "transparency", 1.0, 0.28)
		tw2.tween_property(sp, "scale", Vector3.ONE * 0.04, 0.3)
		tw2.chain().tween_callback(sp.queue_free)


static func burst(parent: Node, pos: Vector3, color: Color = GOLD, count: int = 12, speed: float = 3.2, size: float = 0.24, tex: String = "fx_spark", lifetime: float = 0.55, additive: bool = true) -> void:
	if not is_instance_valid(parent):
		return
	for i in range(count):
		var ang: float = randf() * TAU
		var up: float = randf_range(-0.2, 1.0)
		var dir := Vector3(cos(ang), up, sin(ang)).normalized()
		var sp := _billboard(parent, pos, tex, color.lerp(WHITE, randf() * 0.35), size * randf_range(0.7, 1.25), additive)
		var dist: float = speed * randf_range(0.35, 0.75)
		var tw := sp.create_tween().set_parallel(true)
		tw.tween_property(sp, "position", pos + dir * dist, lifetime * randf_range(0.75, 1.0)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(sp, "transparency", 1.0, lifetime)
		tw.tween_property(sp, "scale", Vector3.ONE * size * 0.05, lifetime)
		tw.chain().tween_callback(sp.queue_free)


static func heal(parent: Node, pos: Vector3) -> void:
	if not is_instance_valid(parent):
		return
	ring(parent, pos, 1.3, Color(0.45, 1.0, 0.55), 0.5, 0.2)
	burst(parent, pos + Vector3(0, 1.0, 0), Color(0.55, 1.0, 0.62), 14, 1.6, 0.22, "fx_spark", 0.7)


static func level_up(parent: Node, pos: Vector3) -> void:
	if not is_instance_valid(parent):
		return
	# three concentric rings launched in quick succession (no timer lambdas: safe if battle ends)
	ring(parent, pos, 3.2, GOLD, 0.7, 0.12)
	ring(parent, pos, 2.7, Color(1.0, 0.92, 0.55), 0.85, 0.1)
	ring(parent, pos, 2.2, GOLD, 1.0, 0.08)
	burst(parent, pos + Vector3(0, 1.2, 0), GOLD, 22, 4.2, 0.32, "fx_spark", 0.9)
	text_popup(parent, pos + Vector3(0, 2.5, 0), "LEVEL UP!", GOLD, 0.0055, 1.1, 0.55)


static func text_popup(parent: Node, world_pos: Vector3, text: String, color: Color = WHITE, pixel: float = 0.0042, duration: float = 0.8, rise: float = 0.9) -> void:
	if not is_instance_valid(parent):
		return
	var l := Label3D.new()
	l.text = text
	l.font = Assets.font("pixel_bold")
	l.font_size = 48
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 12
	l.outline_modulate = Color(0.05, 0.05, 0.09, 1.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.shaded = false
	l.position = world_pos
	l.render_priority = 5
	parent.add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position", world_pos + Vector3(0, rise, 0), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "modulate:a", 0.0, duration * 0.35).set_delay(duration * 0.65)
	tw.chain().tween_callback(l.queue_free)


static func damage_number(parent: Node, world_pos: Vector3, amount, color: Color = WHITE, big: bool = false, crit: bool = false, prefix: String = "") -> void:
	if not is_instance_valid(parent):
		return
	var txt: String = prefix + str(amount)
	if crit:
		txt += "!"
	var px: float = 0.0042
	if big:
		px = 0.0056
	if crit:
		px *= 1.18
	var l := Label3D.new()
	l.text = txt
	l.font = Assets.font("pixel_bold")
	l.font_size = 48
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 12
	l.outline_modulate = Color(0.05, 0.05, 0.09, 1.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.shaded = false
	l.position = world_pos + Vector3(randf_range(-0.35, 0.35), randf_range(0.1, 0.4), randf_range(-0.2, 0.2))
	l.render_priority = 6
	parent.add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position", l.position + Vector3(randf_range(-0.15, 0.15), 1.15, 0), 0.62).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "modulate:a", 0.0, 0.26).set_delay(0.46)
	tw.chain().tween_callback(l.queue_free)


## Ground growth ring used by enemy slam telegraphs. Returns the ring node (caller frees).
static func telegraph_ring(parent: Node, pos: Vector3, radius: float, duration: float, color: Color = Color(1.0, 0.25, 0.2)) -> MeshInstance3D:
	var mi := _flat_quad(parent, Vector3(pos.x, 0.075, pos.z), "fx_ring", Color(color.r, color.g, color.b, 0.85), radius, false)
	mi.scale = Vector3.ONE * (radius * 0.18)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * (radius * 0.98), duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	return mi


## Rectangular charge-lane telegraph on the floor. Returns node (caller frees).
static func telegraph_line(parent: Node, from: Vector3, to: Vector3, width: float, duration: float, color: Color = Color(1.0, 0.25, 0.2)) -> MeshInstance3D:
	var d := to - from
	d.y = 0
	var length := d.length()
	if length < 0.1:
		length = 0.1
	var mid := (from + to) * 0.5
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(length, width)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r, color.g, color.b, 0.42)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	mi.material_override = m
	mi.position = Vector3(mid.x, 0.065, mid.z)
	mi.rotation.y = atan2(-d.z, d.x)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "transparency", 0.55, duration)
	return mi
