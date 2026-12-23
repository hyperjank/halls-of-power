class_name GeoBuilder
extends RefCounted
## Accumulates textured, vertex-coloured, world-space-UV geometry for one material bucket
## and commits it as a single ArrayMesh (keeps arena draw calls low and PS1-authentic).

var st: SurfaceTool
var tri_count: int = 0


func _init() -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


static func to_linear(col: Color) -> Color:
	return Color(_s2l(col.r), _s2l(col.g), _s2l(col.b), 1.0)


static func _s2l(v: float) -> float:
	v = clampf(v, 0.0, 1.0)
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)


static func shade(col: Color, f: float) -> Color:
	return Color(clampf(col.r * f, 0.0, 1.0), clampf(col.g * f, 0.0, 1.0), clampf(col.b * f, 0.0, 1.0), 1.0)


func _uv_for(p: Vector3, n: Vector3, s: float) -> Vector2:
	if absf(n.y) >= absf(n.x) and absf(n.y) >= absf(n.z):
		return Vector2(p.x, p.z) * s
	elif absf(n.x) >= absf(n.z):
		return Vector2(p.z, -p.y) * s
	else:
		return Vector2(p.x, -p.y) * s


func _vert(p: Vector3, n: Vector3, col: Color, uv_scale: float) -> void:
	st.set_normal(n)
	st.set_color(to_linear(col))
	st.set_uv(_uv_for(p, n, uv_scale))
	st.add_vertex(p)


## Adds a quad with the given desired outward normal. Winding is fixed automatically.
func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, normal: Vector3 = Vector3.ZERO, uv_scale: float = 1.0) -> void:
	var n := normal
	if n.length_squared() < 0.0001:
		n = (b - a).cross(c - a).normalized() * -1.0
	var cur := (b - a).cross(c - a)
	if cur.dot(n) > 0.0:
		var tmp := b
		b = d
		d = tmp
	_vert(a, n, color, uv_scale)
	_vert(b, n, color, uv_scale)
	_vert(c, n, color, uv_scale)
	_vert(a, n, color, uv_scale)
	_vert(c, n, color, uv_scale)
	_vert(d, n, color, uv_scale)
	tri_count += 2


func add_box(center: Vector3, size: Vector3, color: Color, uv_scale: float = 1.0, top_color = null, side_shade: bool = true) -> void:
	var h := size * 0.5
	var x0 := center.x - h.x
	var x1 := center.x + h.x
	var y0 := center.y - h.y
	var y1 := center.y + h.y
	var z0 := center.z - h.z
	var z1 := center.z + h.z
	var tc: Color = color if top_color == null else top_color
	var sf := 0.93 if side_shade else 1.0
	var ss := 0.84 if side_shade else 1.0
	# top (+Y), bottom (-Y)
	add_quad(Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), tc, Vector3.UP, uv_scale)
	add_quad(Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x0, y0, z0), shade(color, 0.62), Vector3.DOWN, uv_scale)
	# +Z, -Z
	add_quad(Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), shade(color, sf), Vector3(0, 0, 1), uv_scale)
	add_quad(Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), shade(color, sf * 0.96), Vector3(0, 0, -1), uv_scale)
	# +X, -X
	add_quad(Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), shade(color, ss), Vector3(1, 0, 0), uv_scale)
	add_quad(Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), shade(color, ss), Vector3(-1, 0, 0), uv_scale)


## Flat floor rectangle spanning x0..x1, z0..z1 at height y, facing up.
func add_floor(x0: float, x1: float, z0: float, z1: float, y: float, color: Color, uv_scale: float = 1.0) -> void:
	add_quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), color, Vector3.UP, uv_scale)


## Flat ceiling rectangle facing down.
func add_ceiling(x0: float, x1: float, z0: float, z1: float, y: float, color: Color, uv_scale: float = 1.0) -> void:
	add_quad(Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0), color, Vector3.DOWN, uv_scale)


## A vertical wall slab from (x0,z0) to (x1,z1) of thickness t, bottom y0..y1.
func add_wall(x0: float, z0: float, x1: float, z1: float, y0: float, y1: float, thick: float, color: Color, uv_scale: float = 1.0, top_color = null) -> void:
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var sx := absf(x1 - x0)
	var sz := absf(z1 - z0)
	if sx < 0.001:
		sx = thick
	if sz < 0.001:
		sz = thick
	add_box(Vector3(cx, (y0 + y1) * 0.5, cz), Vector3(sx, y1 - y0, sz), color, uv_scale, top_color)


## Box collider helper is in ArenaBuilder; this only builds visuals.
func commit(tex_name: String, mat_params: Dictionary = {}) -> MeshInstance3D:
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Assets.surface_mat(tex_name, mat_params)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
