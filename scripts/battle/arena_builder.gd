class_name ArenaBuilder
extends RefCounted
## Builds every tactical school battlefield out of procedural architecture (GeoBuilder),
## modular Blender GLB props and simple collision boxes.  Layouts are code-driven because
## each location has a distinct floor-plan silhouette; all *content* (which territory uses
## which layout, waves, leaders) is data-driven in data/territories.json + encounters.json.

# Footprint multiplier applied uniformly to each layout's geometry, colliders and markers.
# Bigger halls/outdoors give the game a sense of scale without editing every coordinate.
const LAYOUT_SCALE := {
	"classroom_wing": 1.0,   # tutorial layout stays tight; its door routing is unscaled
	"hallway": 1.35, "playground": 1.6, "cafeteria": 1.0, "art_room": 1.4, "gym": 1.0,
	"library": 1.0, "computer_lab": 1.45, "science_lab": 1.5, "admin": 1.45,
	"schoolyard": 1.6, "auditorium": 1.65, "campus_showdown": 1.0,
}
const GLOW := {"emission": 0.55, "tex_mix": 0.9, "affine": 0.0}


## Hand-authored east wing shell: floor + ceiling + 3 walls, opening the old room's east
## side through [old_zmin..old_zmax], with short return walls outside that gap.
## Keeps rooms open-plan for AI and skirmish rings without a uniform scale hack.
static func _east_wing(c: Ctx, old_xmax: float, old_zmin: float, old_zmax: float, x1: float, z0: float, z1: float,
		H: float, floor_bucket: String, floor_color: Color, uv: float, wall_color: Color, wall_tex: String = "wall_plaster") -> void:
	c.b(floor_bucket).add_floor(old_xmax, x1, z0, z1, 0.0, floor_color, uv)
	c.ceiling(old_xmax, x1, z0, z1, H)
	c.wall(old_xmax, z0, x1, z0, 0, H, 0.3, wall_color, wall_tex)
	c.wall(old_xmax, z1, x1, z1, 0, H, 0.3, wall_color, wall_tex)
	c.wall(x1, z0, x1, z1, 0, H, 0.3, wall_color, wall_tex)
	if z0 < old_zmin - 0.01:
		c.wall(old_xmax + 0.15, z0, old_xmax + 0.15, old_zmin, 0, H, 0.3, wall_color, wall_tex)
	if z1 > old_zmax + 0.01:
		c.wall(old_xmax + 0.15, old_zmax, old_xmax + 0.15, z1, 0, H, 0.3, wall_color, wall_tex)
const WARM := Color(1.0, 0.94, 0.82)
const COOL := Color(0.86, 0.93, 1.0)
const WOODC := Color(0.95, 0.86, 0.72)
const WHITE := Color(1, 1, 1)
const TRIM := Color(0.52, 0.34, 0.20)
const WAINSCOT := Color(0.56, 0.74, 0.86)

const INTERIOR := {
	"sun_dir": Vector3(0.34, 0.82, 0.46), "sun_color": Color(1.0, 0.9, 0.72), "ambient_color": Color(0.46, 0.48, 0.58),
	"fog_color": Color(0.62, 0.72, 0.82), "fog_start": 15.0, "fog_end": 44.0, "affine": 0.0, "snap_grid": 180.0
}
const OUTDOOR := {
	"sun_dir": Vector3(0.45, 0.8, 0.4), "sun_color": Color(1.0, 0.95, 0.8), "ambient_color": Color(0.54, 0.6, 0.72),
	"fog_color": Color(0.72, 0.86, 0.95), "fog_start": 28.0, "fog_end": 100.0, "affine": 0.0, "snap_grid": 180.0
}


const PROP_COLS := {
	"desk": Vector3(1.15, 0.78, 0.75), "teacher_desk": Vector3(1.5, 0.9, 0.8),
	"locker_bank": Vector3(2.2, 2.0, 0.5), "bookshelf": Vector3(1.4, 1.9, 0.42),
	"cafeteria_table": Vector3(2.0, 0.78, 0.9), "bench": Vector3(1.6, 0.75, 0.55),
	"trophy_case": Vector3(1.1, 1.8, 0.45), "vending_machine": Vector3(1.0, 2.0, 0.75),
	"computer_station": Vector3(1.1, 1.0, 0.7), "art_easel": Vector3(0.65, 1.5, 0.55),
	"bleachers": Vector3(4.2, 1.5, 2.2), "planter": Vector3(1.3, 0.65, 1.3),
	"trash_can": Vector3(0.55, 0.85, 0.55), "water_fountain": Vector3(0.75, 1.0, 0.55),
	"basketball_hoop": Vector3(0.4, 3.1, 0.4), "podium": Vector3(0.95, 1.05, 0.65),
	"tree": Vector3(0.5, 3.4, 0.5), "swing_set": Vector3(2.4, 1.9, 0.3),
	"bike_rack": Vector3(1.3, 1.0, 0.5), "filing_cabinet": Vector3(1.1, 1.35, 0.55),
	"flag": Vector3(0.18, 3.0, 0.18),
}


class Ctx:
	var root: Node3D
	var props_root: Node3D
	var colliders: StaticBody3D
	var geo: Dictionary = {}
	var bucket_extra: Dictionary = {}
	var params: Dictionary = {}
	var indoor: bool = true
	var bounds: Rect2 = Rect2(-10, -10, 20, 20)
	var player_spawn: Vector3 = Vector3.ZERO
	var ally_spawns: Array = []
	var spawn_points: Array = []
	var layout_name: String = ""
	var ceiling_h: float = 4.2
	var hero_center: Vector3 = Vector3.ZERO

	func b(tex: String, extra: Dictionary = {}) -> GeoBuilder:
		if not geo.has(tex):
			geo[tex] = GeoBuilder.new()
			bucket_extra[tex] = extra
		return geo[tex]

	func prop(key: String, x: float, z: float, rot_deg: float = 0.0, y: float = 0.0, scl: float = 1.0) -> Node3D:
		var n: Node3D = Assets.spawn_prop(key, params)
		n.position = Vector3(x, y, z)
		n.rotation.y = deg_to_rad(rot_deg)
		n.scale = Vector3.ONE * scl
		props_root.add_child(n)
		# solid furniture gets a static collider (wall-mounted / ceiling decor is skipped)
		if PROP_COLS.has(key) and y < 0.45:
			var dim: Vector3 = PROP_COLS[key] * scl
			block(x, z, dim.x, dim.z, rot_deg, y, y + dim.y)
		return n

	func block(cx: float, cz: float, sx: float, sz: float, rot_deg: float = 0.0, y0: float = 0.0, y1: float = 4.2) -> void:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(sx, y1 - y0, sz)
		cs.shape = shape
		cs.position = Vector3(cx, (y0 + y1) * 0.5, cz)
		cs.rotation.y = deg_to_rad(rot_deg)
		colliders.add_child(cs)

	func wall(x0: float, z0: float, x1: float, z1: float, y0: float, y1: float, thick: float, color: Color,
			tex: String = "wall_plaster", uv: float = 0.55, collide: bool = true, top_color = null) -> void:
		b(tex).add_wall(x0, z0, x1, z1, y0, y1, thick, color, uv, top_color)
		if collide:
			var cx: float = (x0 + x1) * 0.5
			var cz: float = (z0 + z1) * 0.5
			var sx: float = absf(x1 - x0)
			var sz: float = absf(z1 - z0)
			if sx < 0.01:
				sx = thick
			if sz < 0.01:
				sz = thick
			block(cx, cz, sx, sz, 0.0, y0, y1)

	func ceiling(x0: float, x1: float, z0: float, z1: float, y: float, collide: bool = true) -> void:
		b("ceiling").add_ceiling(x0, x1, z0, z1, y, WHITE, 0.55)
		if collide:
			block((x0 + x1) * 0.5, (z0 + z1) * 0.5, absf(x1 - x0), absf(z1 - z0), 0.0, y, y + 0.25)

	func light_panel(cx: float, cz: float, y: float, sx: float, sz: float) -> void:
		b("window_pane", GLOW).add_box(Vector3(cx, y - 0.035, cz), Vector3(sx, 0.05, sz), Color(1.0, 0.98, 0.88), 1.0)

	## Window in a wall of constant X. facing=+1 for rooms on the +X side.
	func window_x(x: float, z: float, y: float = 2.2, w: float = 2.4, h: float = 1.4, facing: int = 1) -> void:
		b("window_pane", GLOW).add_box(Vector3(x, y, z), Vector3(0.05, h, w), Color(0.78, 0.92, 1.0), 1.0)
		var fx: float = x + facing * 0.07
		var wb: GeoBuilder = b("wood")
		var fc := Color(0.96, 0.95, 0.9)
		wb.add_box(Vector3(fx, y + h * 0.5 + 0.03, z), Vector3(0.10, 0.10, w + 0.22), fc)
		wb.add_box(Vector3(fx, y - h * 0.5 - 0.03, z), Vector3(0.10, 0.10, w + 0.22), fc)
		wb.add_box(Vector3(fx, y, z - w * 0.5 - 0.03), Vector3(0.10, h, 0.10), fc)
		wb.add_box(Vector3(fx, y, z + w * 0.5 + 0.03), Vector3(0.10, h, 0.10), fc)
		wb.add_box(Vector3(fx, y, z), Vector3(0.08, h, 0.07), fc)

	## Window in a wall of constant Z. facing=+1 for rooms on the +Z side.
	func window_z(z: float, x: float, y: float = 2.2, w: float = 2.4, h: float = 1.4, facing: int = 1) -> void:
		b("window_pane", GLOW).add_box(Vector3(x, y, z), Vector3(w, h, 0.05), Color(0.78, 0.92, 1.0), 1.0)
		var fz: float = z + facing * 0.07
		var wb: GeoBuilder = b("wood")
		var fc := Color(0.96, 0.95, 0.9)
		wb.add_box(Vector3(x, y + h * 0.5 + 0.03, fz), Vector3(w + 0.22, 0.10, 0.10), fc)
		wb.add_box(Vector3(x, y - h * 0.5 - 0.03, fz), Vector3(w + 0.22, 0.10, 0.10), fc)
		wb.add_box(Vector3(x - w * 0.5 - 0.03, y, fz), Vector3(0.10, h, 0.10), fc)
		wb.add_box(Vector3(x + w * 0.5 + 0.03, y, fz), Vector3(0.10, h, 0.10), fc)
		wb.add_box(Vector3(x, y, fz), Vector3(0.07, h, 0.08), fc)

	func wainscot_x(x: float, z0: float, z1: float, facing: int, color: Color = WAINSCOT, h: float = 1.1) -> void:
		var cx: float = x + facing * 0.035
		b("wall_plaster").add_box(Vector3(cx, h * 0.5, (z0 + z1) * 0.5), Vector3(0.07, h, absf(z1 - z0)), color, 0.55)
		b("wood").add_box(Vector3(cx + facing * 0.02, h + 0.04, (z0 + z1) * 0.5), Vector3(0.10, 0.09, absf(z1 - z0)), TRIM, 0.8)

	func wainscot_z(z: float, x0: float, x1: float, facing: int, color: Color = WAINSCOT, h: float = 1.1) -> void:
		var cz: float = z + facing * 0.035
		b("wall_plaster").add_box(Vector3((x0 + x1) * 0.5, h * 0.5, cz), Vector3(absf(x1 - x0), h, 0.07), color, 0.55)
		b("wood").add_box(Vector3((x0 + x1) * 0.5, h + 0.04, cz + facing * 0.02), Vector3(absf(x1 - x0), 0.09, 0.10), TRIM, 0.8)

	func tree(x: float, z: float, scl: float = 1.0, with_block: bool = true) -> void:
		prop("tree", x, z, randf() * 360.0, 0.0, scl)
		if with_block:
			block(x, z, 0.6 * scl, 0.6 * scl, 0.0, 0.0, 3.0)

	func fence_line(x0: float, z0: float, x1: float, z1: float, height: float = 1.7) -> void:
		var wood: GeoBuilder = b("wood")
		var col := Color(0.84, 0.78, 0.68)
		var dx: float = x1 - x0
		var dz: float = z1 - z0
		var length: float = sqrt(dx * dx + dz * dz)
		var posts: int = max(2, int(round(length / 2.0)))
		var horiz: bool = absf(dx) >= absf(dz)
		for i in range(posts + 1):
			var t: float = float(i) / float(posts)
			var px: float = x0 + dx * t
			var pz: float = z0 + dz * t
			wood.add_box(Vector3(px, height * 0.5, pz), Vector3(0.18, height, 0.18), col, 1.5)
		for ry in [height * 0.35, height * 0.8]:
			var cx: float = (x0 + x1) * 0.5
			var cz: float = (z0 + z1) * 0.5
			if horiz:
				wood.add_box(Vector3(cx, ry, cz), Vector3(absf(dx), 0.12, 0.10), col, 1.5)
			else:
				wood.add_box(Vector3(cx, ry, cz), Vector3(0.10, 0.12, absf(dz)), col, 1.5)
		# collider
		if horiz:
			block((x0 + x1) * 0.5, (z0 + z1) * 0.5, absf(dx) + 0.2, 0.4, 0.0, 0.0, height + 0.5)
		else:
			block((x0 + x1) * 0.5, (z0 + z1) * 0.5, 0.4, absf(dz) + 0.2, 0.0, 0.0, height + 0.5)

	func fence_ring(x0: float, z0: float, x1: float, z1: float, height: float = 1.7) -> void:
		fence_line(x0, z0, x1, z0, height)
		fence_line(x1, z0, x1, z1, height)
		fence_line(x1, z1, x0, z1, height)
		fence_line(x0, z1, x0, z0, height)

	func commit_all() -> void:
		for tex in geo.keys():
			var gb: GeoBuilder = geo[tex]
			if gb.tri_count == 0:
				continue
			var merged: Dictionary = params.duplicate()
			var ex: Dictionary = bucket_extra.get(tex, {})
			for k in ex.keys():
				merged[k] = ex[k]
			var mi: MeshInstance3D = gb.commit(tex, merged)
			mi.name = "Geo_" + tex
			root.add_child(mi)


# =====================================================================  WHOLE-SCHOOL FINALE
# Pinecrest Campus: one connected 57 x 42 m open-plan campus — courtyard with trees and paths,
# main hallway of lockers, classroom/arts wing, gymnasium + aux gym, full auditorium with stage,
# and a cafeteria. Zone edges are architectural (floors, roofs, fascia, columns, furniture), not
# solid internal walls, so AI can cross the whole building without a navmesh.
static func _campus_showdown(c: Ctx) -> void:
	# HAND-AUTHORED CAMPUS FINALE v2: 110 x 80 m outdoor three-lane war map.
	# Central avenue (east-west) + north lane to Auditorium HQ + south lane to Front Gate/Cafeteria;
	# divider walls leave centre gates that war mode opens as bases fall.
	var H: float = 6.5
	c.ceiling_h = 5.2
	c.params = OUTDOOR.duplicate()
	c.params["fog_start"] = 34.0
	c.params["fog_end"] = 150.0
	c.indoor = false
	c.bounds = Rect2(-55, -40, 110, 80)
	c.player_spawn = Vector3(0, 0, 34.0)
	c.ally_spawns = [Vector3(-2.0, 0, 34.8), Vector3(2.0, 0, 34.8), Vector3(-3.4, 0, 35.6), Vector3(3.4, 0, 35.6), Vector3(0, 0, 36.2)]
	c.hero_center = Vector3(0, 0, 0)
	c.spawn_points = [
		Vector3(-24, 0, 0), Vector3(-10, 0, 4), Vector3(10, 0, -4), Vector3(24, 0, 0),
		Vector3(-40, 0, 0), Vector3(40, 0, 0), Vector3(0, 0, -22), Vector3(-8, 0, -26),
		Vector3(8, 0, -26), Vector3(0, 0, 26), Vector3(-10, 0, 20), Vector3(10, 0, 24),
		Vector3(34, 0, 20), Vector3(30, 0, 27), Vector3(-34, 0, 20), Vector3(-40, 0, 26),
		Vector3(-40, 0, -18), Vector3(40, 0, -18), Vector3(-20, 0, -28), Vector3(20, 0, -28),
		Vector3(0, 0, 12), Vector3(0, 0, -12), Vector3(46, 0, 0), Vector3(-46, 0, 0),
		Vector3(14, 0, 28), Vector3(-16, 0, 28),
	]
	# grounds
	c.b("floor_grass").add_floor(-54.5, 54.5, -39.5, 39.5, 0.0, Color(0.82, 0.9, 0.78), 0.28)
	c.b("floor_linoleum").add_floor(-50, 50, -9, 9, 0.008, Color(0.9, 0.86, 0.78), 0.5)
	c.b("floor_linoleum").add_floor(-7, 7, -30, 30, 0.009, Color(0.9, 0.86, 0.78), 0.5)
	c.b("floor_tile_blue").add_floor(-18, 2, 12, 30, 0.008, Color(0.84, 0.78, 0.7), 0.5)
	c.b("floor_tile_blue").add_floor(24, 44, 12, 30, 0.008, Color(0.92, 0.86, 0.74), 0.5)
	c.b("floor_wood").add_floor(33, 49, -12, 12, 0.008, Color(0.88, 0.66, 0.44), 0.45)
	c.b("floor_wood").add_floor(-49, -33, -12, 12, 0.008, Color(0.88, 0.66, 0.44), 0.45)
	c.b("floor_wood").add_floor(-15, 15, -36, -19, 0.008, Color(0.86, 0.76, 0.84), 0.45)
	c.b("floor_wood").add_floor(-7, 7, 27, 39, 0.008, Color(0.78, 0.5, 0.38), 0.45)
	# central plaza ring + fountain base
	for rr in [12.0, 9.5]:
		c.b("floor_linoleum").add_box(Vector3(0, 0.02, 0), Vector3(rr, 0.02, 0.25), Color(0.96, 0.92, 0.84), 0.6)
	c.b("floor_linoleum").add_box(Vector3(0, 0.02, 0), Vector3(0.25, 0.02, 19.0), Color(0.96, 0.92, 0.84), 0.6)
	# outer brick perimeter walls
	c.wall(-55, -40, 55, -40, 0, 4.2, 0.5, Color(0.82, 0.62, 0.5), "wall_brick")
	c.wall(-55, 40, 55, 40, 0, 4.2, 0.5, Color(0.82, 0.62, 0.5), "wall_brick")
	c.wall(-55, -40, -55, 40, 0, 4.2, 0.5, Color(0.82, 0.62, 0.5), "wall_brick")
	c.wall(55, -40, 55, 40, 0, 4.2, 0.5, Color(0.82, 0.62, 0.5), "wall_brick")
	# lane divider buildings (solid, human-scale, with gap gates at centre x[-6,6])
	var wallc := Color(0.86, 0.8, 0.68)
	for seg in [Vector4(-32, -12, -14, -8), Vector4(12, 32, -14, -8), Vector4(-32, -12, 8, 14), Vector4(12, 32, 8, 14)]:
		var cx: float = (seg.x + seg.y) * 0.5
		var cz: float = (seg.z + seg.w) * 0.5
		var wx: float = seg.y - seg.x
		var wz: float = seg.w - seg.z
		c.b("wall_plaster").add_box(Vector3(cx, 3.2, cz), Vector3(wx, 6.4, wz), wallc, 0.55)
		c.b("wall_brick").add_box(Vector3(cx, 0.6, cz), Vector3(wx + 0.08, 1.2, wz + 0.08), Color(0.72, 0.52, 0.42), 0.6)
		c.block(cx, cz, wx, wz, 0.0, 0.0, 6.4)
		for wi in range(int(wx / 6.0)):
			c.b("window_pane", GLOW).add_box(Vector3(seg.x + 3.0 + wi * 6.0, 3.6, cz + (wz * 0.5 + 0.06) * (1.0 if cz > 0 else -1.0)), Vector3(1.8, 1.6, 0.06), Color(0.78, 0.86, 0.94), 1.0)
	# gym / auditorium / cafeteria / west hall / front gate facades (props and low colliders kept open)
	c.b("wall_plaster_blue").add_box(Vector3(41, 2.4, -14.4), Vector3(16.0, 4.8, 0.5), Color(0.84, 0.9, 1.0), 0.55)
	c.b("wall_plaster").add_box(Vector3(-41, 2.4, 14.4), Vector3(16.0, 4.8, 0.5), Color(0.96, 0.86, 0.72), 0.55)
	c.b("wall_plaster").add_box(Vector3(0, 3.2, -35.6), Vector3(24.0, 6.4, 0.8), Color(0.74, 0.66, 0.82), 0.6)
	c.b("fabric").add_box(Vector3(0, 3.4, -34.8), Vector3(8.0, 3.4, 0.2), Color(0.56, 0.16, 0.22), 0.7)
	c.b("metal").add_box(Vector3(0, 1.8, 38.4), Vector3(14.0, 3.6, 0.4), Color(0.48, 0.52, 0.58), 0.7)
	for gx in [-46, -17, 17, 46]:
		c.prop("planter", gx, 0.0, 0.0, 0.0, 0.9)
	for bz in [-22.0, 22.0]:
		c.prop("bench", -22.0, bz, 0.0)
		c.prop("bench", 22.0, bz, 0.0)
	for tx in [-44.0, 44.0]:
		c.prop("flag", tx, 33.0, 0.0)
	for tz in [-26.0, 26.0]:
		c.prop("tree", -46.0, tz, 0.0)
		c.prop("tree", 46.0, tz, 0.0)
	for tx in [-24.0, -12.0, 12.0, 24.0]:
		c.prop("trash_can", tx, 10.4)
		c.prop("trash_can", tx, -10.4)
	c.prop("water_fountain", 20.0, 28.0, 90.0)
	c.prop("vending_machine", -24.0, 29.0, 0.0)
	# trees/planters along lanes
	for tz in [-32.0, -22.0, 32.0]:
		c.prop("tree", -18.0 if tz < 0 else -24.0, tz, 0.0)
		c.prop("tree", 18.0 if tz < 0 else 24.0, tz, 0.0)
	# lawn hedges + brick walk paths between lanes (visual density, non-blocking)
	for hz in [-18.0, 20.0]:
		for hx in [-44.0, -30.0, 30.0, 44.0]:
			c.b("fabric").add_box(Vector3(hx, 0.35, hz), Vector3(7.5, 0.7, 0.8), Color(0.2, 0.5, 0.24), 0.8)
	c.b("wall_brick").add_floor(-2.2, 2.2, -26.0, 34.0, 0.028, Color(0.86, 0.72, 0.58), 0.7)
	c.b("wall_brick").add_floor(-48.0, 48.0, -2.2, 2.2, 0.028, Color(0.86, 0.72, 0.58), 0.7)
	# small cover props at gates/shortcuts
	for sz in [-12.0, 12.0]:
		c.prop("cafeteria_table", 8.0, sz, 0.0)
		c.prop("cafeteria_table", -8.0, sz, 0.0)
	# HQ steps / stage in front of auditorium
	c.b("wood").add_box(Vector3(0, 0.4, -31.0), Vector3(14.0, 0.8, 4.0), Color(0.74, 0.58, 0.44), 0.6)
	c.block(0, -31.0, 14.0, 4.0, 0.0, 0.0, 0.8)
	# street lights (light panels at high posts via boxes)
	for lp in [Vector2(-40, 9), Vector2(-15, 9), Vector2(15, 9), Vector2(40, 9), Vector2(-40, -9), Vector2(-15, -9), Vector2(15, -9), Vector2(40, -9), Vector2(0, -24), Vector2(-10, 26), Vector2(10, 26), Vector2(34, 21)]:
		c.b("metal").add_box(Vector3(lp.x, 2.4, lp.y), Vector3(0.16, 4.8, 0.16), Color(0.24, 0.26, 0.3), 0.7)
		c.b("window_pane", GLOW).add_box(Vector3(lp.x, 4.9, lp.y), Vector3(1.1, 0.4, 1.1), Color(1.0, 0.92, 0.7), 1.0)

static func build(parent: Node3D, layout_id: String) -> Dictionary:
	var c := Ctx.new()
	c.layout_name = layout_id
	c.root = Node3D.new()
	c.root.name = "Arena_" + layout_id
	parent.add_child(c.root)
	c.props_root = Node3D.new()
	c.props_root.name = "Props"
	c.root.add_child(c.props_root)
	c.colliders = StaticBody3D.new()
	c.colliders.name = "Colliders"
	c.colliders.collision_layer = 1
	c.colliders.collision_mask = 0
	c.root.add_child(c.colliders)
	c.params = INTERIOR.duplicate()
	match layout_id:
		"classroom_wing": _classroom_wing(c)
		"hallway": _hallway(c)
		"playground": _playground(c)
		"cafeteria": _cafeteria(c)
		"art_room": _art_room(c)
		"gym": _gym(c)
		"library": _library(c)
		"computer_lab": _computer_lab(c)
		"science_lab": _science_lab(c)
		"admin": _admin(c)
		"schoolyard": _schoolyard(c)
		"auditorium": _auditorium(c)
		"campus_showdown": _campus_showdown(c)
		_:
			push_error("Unknown layout: " + layout_id)
			_classroom_wing(c)
	# ---- uniform world scale for a larger sense of scale (actors/camera stay normal size)
	var scl: float = float(LAYOUT_SCALE.get(layout_id, 1.0))
	if absf(scl - 1.0) > 0.001:
		c.root.scale = Vector3.ONE * scl
		var sc3 := Vector3(scl, 1.0, scl)
		c.player_spawn *= sc3
		c.hero_center *= sc3
		c.ceiling_h *= scl
		for i in c.ally_spawns.size():
			c.ally_spawns[i] = c.ally_spawns[i] * sc3
		for i in c.spawn_points.size():
			c.spawn_points[i] = c.spawn_points[i] * sc3
		c.bounds = Rect2(c.bounds.position * scl, c.bounds.size * scl)
		c.params = c.params.duplicate()
		c.params["fog_start"] = float(c.params.get("fog_start", 18.0)) * scl
		c.params["fog_end"] = float(c.params.get("fog_end", 58.0)) * scl
	c.commit_all()
	if c.hero_center == Vector3.ZERO:
		c.hero_center = Vector3(c.bounds.position.x + c.bounds.size.x * 0.5, 0, c.bounds.position.y + c.bounds.size.y * 0.5)
	return {
		"layout": layout_id, "indoor": c.indoor, "params": c.params, "bounds": c.bounds,
		"player_spawn": c.player_spawn, "ally_spawns": c.ally_spawns, "spawn_points": c.spawn_points,
		"center": c.hero_center, "root": c.root, "ceiling_h": c.ceiling_h
	}


# =====================================================================  VERTICAL SLICE HERO
# Room 1A: a classroom + adjacent hallway + a larger shared lobby.
static func _classroom_wing(c: Ctx) -> void:
	var H: float = 4.2
	c.ceiling_h = H
	c.player_spawn = Vector3(0, 0, 10.4)
	c.ally_spawns = [Vector3(-1.6, 0, 10.9), Vector3(1.6, 0, 10.9), Vector3(-2.6, 0, 11.7), Vector3(2.6, 0, 11.7)]
	c.spawn_points = [Vector3(-5, 0, -11.2), Vector3(5, 0, -11.2), Vector3(-5, 0, -6.5), Vector3(5, 0, -6.5),
		Vector3(0, 0, -12.0), Vector3(-2.5, 0, -9.5), Vector3(2.5, 0, -9.5), Vector3(-7.5, 0, 0.5), Vector3(7.5, 0, 0.5),
		Vector3(0, 0, 0.2), Vector3(-8.6, 0, -0.8), Vector3(8.4, 0, 1.8), Vector3(-4.5, 0, -3.2), Vector3(4.5, 0, -3.2),
		Vector3(13.5, 0, -7.5), Vector3(21.5, 0, -8.0), Vector3(14.0, 0, 8.0), Vector3(22.0, 0, 9.0),
		Vector3(30.0, 0, 9.5), Vector3(33.0, 0, -8.0), Vector3(29.0, 0, 3.0), Vector3(17.0, 0, 14.5), Vector3(25.0, 0, 15.0)]
	c.bounds = Rect2(-10.5, -14.5, 47.0, 33.5)
	c.hero_center = Vector3(18.0, 0, 2.0)

	# ---- floors & ceilings
	c.b("floor_wood").add_floor(-8, 8, -14, -2, 0.0, WHITE, 0.5)
	c.b("floor_linoleum").add_floor(-10, 10, -2, 3, 0.0, WHITE, 0.5)
	c.b("floor_linoleum").add_floor(-7, 7, 3, 13, 0.0, WHITE, 0.5)
	c.ceiling(-8, 8, -14, -2, H)
	c.ceiling(-10, 10, -2, 3, H)
	c.ceiling(-7, 7, 3, 13, H)

	# ---- classroom shell (x -8..8, z -14..-2), two doorways into the hall
	c.wall(-8.15, -14, 8.15, -14, 0, H, 0.3, WHITE)
	c.wall(-8, -14.15, -8, -1.85, 0, H, 0.3, WHITE)
	c.wall(8, -14.15, 8, -1.85, 0, H, 0.3, WHITE)
	# wall between classroom and hallway with two 1.6m door gaps
	c.wall(-8.1, -2, -6.1, -2, 0, H, 0.26, WHITE)
	c.wall(-4.5, -2, 4.5, -2, 0, H, 0.26, WHITE)
	c.wall(6.1, -2, 8.1, -2, 0, H, 0.26, WHITE)
	c.wall(-6.1, -2, -4.5, -2, 2.45, H, 0.26, WHITE, "wall_plaster", 0.55, true)
	c.wall(4.5, -2, 6.1, -2, 2.45, H, 0.26, WHITE, "wall_plaster", 0.55, true)
	# wainscot inside classroom
	c.wainscot_x(-7.84, -13.8, -2.2, 1)
	c.wainscot_z(-13.84, -7.8, 7.8, 1)
	# classroom windows (left wall) + frames
	c.window_x(-7.83, -11.0, 2.15, 2.4, 1.45, 1)
	c.window_x(-7.83, -7.0, 2.15, 2.4, 1.45, 1)
	c.window_x(7.83, -10.2, 2.15, 2.6, 1.45, -1)

	# teacher wall dressing
	c.prop("chalkboard", 0.0, -13.80, 180.0, 1.95)
	c.prop("clock", 0.0, -13.82, 180.0, 3.42)
	c.prop("bulletin_board", 5.35, -13.82, 180.0, 2.25)
	c.prop("flag", -5.9, -13.35, 180.0, 0.0)
	c.prop("teacher_desk", 3.2, -12.1, 180.0)
	c.prop("bookshelf", -4.8, -13.55, 0.0, 0.0)
	c.block(-4.8, -13.55, 1.45, 0.5, 0.0, 0.0, 2.0)
	c.prop("trash_can", 7.1, -13.1, 0.0)
	c.prop("planter", -7.1, -13.2, 0.0)
	c.block(-7.1, -13.2, 1.0, 1.0, 0.0, 0.0, 0.9)
	# student desks: 6 columns x 3 rows, centre aisle kept clear for brawling
	for row in range(3):
		for col in [-5.9, -4.85, 4.85, 5.9]:
			c.prop("desk", col, -9.3 + row * 2.35, 0.0)
	# a couple of desks are knocked askew for character
	c.prop("desk", -4.0, -3.4, 22.0)
	c.prop("desk", 4.2, -3.1, -18.0)

	# door leaves swung open into the hallway
	c.prop("door", -4.86, -1.25, -108.0, 0.02)
	c.prop("door", 4.86, -1.25, 108.0, 0.02)

	# ---- hallway shell (x -10..10, z -2..3)
	c.wall(-10.15, -2, -10.15, 3, 0, H, 0.3, WHITE)
	# close the two seams where the wider hallway sticks out past the classroom's side walls
	# (without these, x -10.15..-8.1 and 8.1..10.15 at z=-2 led out of bounds)
	c.wall(-10.15, -2, -8.1, -2, 0, H, 0.26, WHITE)
	c.wall(8.1, -2, 10.15, -2, 0, H, 0.26, WHITE)
	# wall between hallway and lobby, opening x -2.4..2.4
	c.wall(-10.15, 3, -2.4, 3, 0, H, 0.26, WHITE)
	c.wall(2.4, 3, 10.15, 3, 0, H, 0.26, WHITE)
	c.wall(-2.4, 3, 2.4, 3, 2.85, H, 0.26, WHITE, "wall_plaster", 0.55, true)
	# wainscot is split around the two classroom doorways so the doors read as open
	c.wainscot_z(-1.80, -7.8, -6.1, -1, WAINSCOT, 1.05)
	c.wainscot_z(-1.80, -4.5, 4.5, -1, WAINSCOT, 1.05)
	c.wainscot_z(-1.80, 6.1, 7.8, -1, WAINSCOT, 1.05)
	c.wainscot_z(2.82, -9.8, -2.5, -1, WAINSCOT, 1.05)
	c.wainscot_z(2.82, 2.5, 9.8, -1, WAINSCOT, 1.05)
	# locker banks along the right hallway wall
	for z in [-0.95, 0.28, 1.51]:
		c.prop("locker_bank", 9.68, z, 90.0)
		c.block(9.68, z, 0.5, 1.22, 0.0, 0.0, 2.0)
	# trophy case, fountain, bulletin board on the left wall
	c.prop("trophy_case", -9.68, -0.6, -90.0)
	c.block(-9.68, -0.6, 0.5, 1.6, 0.0, 0.0, 2.0)
	c.prop("water_fountain", -9.55, 1.25, -90.0)
	c.block(-9.65, 1.25, 0.6, 0.8, 0.0, 0.0, 1.05)
	c.prop("bulletin_board", -9.84, 2.15, -90.0, 2.15)
	c.prop("bench", 6.5, 2.45, 0.0)
	c.prop("trash_can", 8.9, 2.5, 0.0)
	c.prop("planter", -8.4, -1.45, 0.0, 0.0, 0.85)

	# hallway ceiling lights
	for x in [-6.5, 0.0, 6.5]:
		c.light_panel(x, 0.5, H, 2.2, 0.55)

	# ---- lobby / common area (x -7..7, z 3..13)
	c.wall(-7.15, 3, -7.15, 13.15, 0, H, 0.3, WHITE)
	c.wall(-7.15, 13, 7.15, 13, 0, H, 0.3, WHITE)
	c.wainscot_x(-6.84, 3.2, 12.8, 1, Color(0.72, 0.6, 0.48), 1.2)
	c.wainscot_z(12.84, -6.8, 6.8, -1, Color(0.72, 0.6, 0.48), 1.2)
	# lobby windows & front wall
	c.window_x(-6.84, 5.0, 2.35, 2.2, 1.35, 1)
	c.window_z(12.84, 4.4, 2.35, 2.6, 1.35, -1)
	c.window_z(12.84, -4.4, 2.35, 2.6, 1.35, -1)
	c.prop("bulletin_board", 0.0, 12.80, 0.0, 2.2)
	c.prop("clock", 0.0, 12.82, 0.0, 3.35)
	c.prop("trophy_case", -6.6, 10.9, -90.0)
	c.block(-6.6, 10.9, 0.5, 1.6, 0.0, 0.0, 2.0)
	c.prop("locker_bank", -6.68, 5.1, -90.0)
	c.block(-6.68, 5.1, 0.5, 1.22, 0.0, 0.0, 2.0)
	c.prop("vending_machine", 6.55, 9.3, 90.0)
	c.block(6.55, 9.3, 0.85, 1.05, 0.0, 0.0, 2.0)
	c.prop("vending_machine", 6.55, 10.45, 90.0)
	c.block(6.55, 10.45, 0.85, 1.05, 0.0, 0.0, 2.0)
	c.prop("cafeteria_table", -4.2, 7.6, 90.0)
	c.prop("cafeteria_table", 4.2, 7.6, 90.0)
	c.prop("bench", -3.8, 12.45, 0.0)
	c.prop("bench", 3.8, 12.45, 0.0)
	c.prop("planter", -6.2, 4.0, 0.0)
	c.block(-6.2, 4.0, 1.0, 1.0, 0.0, 0.0, 0.9)
	c.prop("planter", 6.2, 4.0, 0.0)
	c.block(6.2, 4.0, 1.0, 1.0, 0.0, 0.0, 0.9)
	c.prop("trash_can", 6.5, 12.2, 0.0)
	c.prop("planter", 6.3, 12.25, 0.0, 0.0, 0.85)
	c.prop("art_easel", 6.4, 5.8, 70.0)
	for p in [Vector2(0, 5.0), Vector2(-3.4, 9.8), Vector2(3.4, 9.8), Vector2(0, 12.0)]:
		c.light_panel(p.x, p.y, H, 2.2, 0.6)

	# ---- EAST WING EXPANSION (v3.3): study hall + loft stage + reading nook
	# Hand-authored annex so the tutorial level is a 47 x 33.5 m school wing instead of
	# a 21 x 28.5 m two-room flat; opens off the lobby's east side and the hallway end.
	var H2: float = 5.4
	c.b("floor_wood").add_floor(10, 36, -12, 19, 0.0, Color(0.84, 0.7, 0.52), 0.5)
	c.b("floor_wood").add_floor(7, 10, 3, 13, 0.0, Color(0.84, 0.7, 0.52), 0.5)
	c.ceiling(10, 36, -12, 19, H2)
	c.ceiling(7, 10, 3, 13, H2)
	# outer shell
	c.wall(10.15, -12, 36.15, -12, 0, H2, 0.3, WHITE)
	c.wall(10.15, 19, 36.15, 19, 0, H2, 0.3, WHITE)
	c.wall(36.15, -12, 36.15, 19, 0, H2, 0.3, WHITE)
	c.wall(10.15, -12, 10.15, -2, 0, H2, 0.3, WHITE)
	c.wall(10.15, 3, 10.15, 19, 0, H2, 0.3, WHITE)
	c.wall(10.15, -2, 10.15, 3, 4.2, H2, 0.3, WHITE)
	c.wall(7.15, 3, 7.15, 13, 4.2, H2, 0.3, WHITE)
	# window wall on the east side
	for wz in [-7.0, 1.0, 9.0, 15.0]:
		c.window_x(35.84, wz, 2.75, 2.8, 1.55, -1)
	# zone floors (slightly raised overlays — depth separated like cafeteria)
	c.b("floor_carpet").add_floor(11.5, 23.0, 2.5, 10.5, 0.026, Color(0.35, 0.46, 0.4), 0.5)
	c.b("floor_tile_blue").add_floor(27.0, 35.0, 12.0, 18.0, 0.026, Color(0.76, 0.82, 0.88), 0.5)
	# west wall lockers + fountain
	for lz in [5.2, 6.45, 7.7, 8.95]:
		c.prop("locker_bank", 10.72, lz, 90.0)
		c.block(10.72, lz, 0.55, 1.22, 0.0, 0.0, 2.0)
	c.prop("water_fountain", 10.6, 11.4, 90.0)
	c.block(10.7, 11.4, 0.6, 0.8, 0.0, 0.0, 1.05)
	c.prop("bulletin_board", 10.35, 14.5, 90.0, 2.1)
	# north wall: bookcases + trophy case
	for bx in [13.0, 15.8, 18.6, 21.4]:
		c.prop("bookshelf", bx, -11.35, 0.0, 0.0, 1.0)
		c.block(bx, -11.35, 1.4, 0.5, 0.0, 0.0, 2.0)
	c.prop("trophy_case", 34.2, -11.55, 0.0)
	c.block(34.2, -11.55, 1.6, 0.5, 0.0, 0.0, 2.0)
	c.prop("bulletin_board", 27.0, -11.8, 0.0, 2.2)
	# study tables around the central aisle (keeps lane from spawn -> loft clear)
	for tz in [-4.0, 4.0]:
		for tx in [14.2, 19.4]:
			c.prop("cafeteria_table", tx, tz - 0.2 if tz < 0 else tz + 1.0, 90.0)
	# benches/planters at rug edge
	c.prop("bench", 12.6, 11.8, 0.0)
	c.prop("bench", 21.8, 11.8, 0.0)
	c.prop("planter", 12.0, 2.0, 0.0)
	c.block(12.0, 2.0, 1.0, 1.0, 0.0, 0.0, 0.9)
	c.prop("planter", 22.5, 11.0, 0.0)
	c.block(22.5, 11.0, 1.0, 1.0, 0.0, 0.0, 0.9)
	c.prop("trash_can", 23.6, 3.0, 0.0)
	c.prop("art_easel", 12.2, -8.8, 65.0)
	# loft stage at east end (x 26..35, z -11..1), 1.35 m high, steps up from the west
	c.b("wood").add_box(Vector3(30.5, 0.675, -5.0), Vector3(9.0, 1.35, 12.0), Color(0.4, 0.28, 0.2), 0.6)
	c.block(30.5, -5.0, 9.0, 12.0, 0.0, 0.0, 1.35)
	var step_hs: Array = [0.34, 0.68, 1.02]
	for si in range(step_hs.size()):
		var sh: float = float(step_hs[si])
		var sx: float = 24.8 + si * 0.42
		c.b("wood").add_box(Vector3(sx, sh * 0.5, -5.0), Vector3(0.42, sh, 4.2), Color(0.45, 0.32, 0.22), 0.6)
		c.block(sx, -5.0, 0.42, 4.2, 0.0, 0.0, sh)
	# on the loft: teacher desk, chalkboard, flag, reading table
	c.prop("chalkboard", 30.5, -11.38, 0.0, 3.3)
	c.prop("flag", 27.2, -10.8, 0.0, 1.35)
	c.prop("teacher_desk", 31.6, -9.8, -8.0, 1.35)
	c.prop("cafeteria_table", 31.0, -3.0, 0.0, 1.35)
	c.prop("bench", 27.8, -3.0, 90.0, 1.35)
	c.prop("bookshelf", 34.3, -6.2, -90.0, 1.35, 1.0)
	c.prop("planter", 27.3, -9.8, 0.0, 1.35, 0.85)
	# south-east reading nook platform (0.9 m) with steps
	c.b("wood").add_box(Vector3(31.0, 0.45, 15.0), Vector3(8.0, 0.9, 6.0), Color(0.36, 0.26, 0.2), 0.6)
	c.block(31.0, 15.0, 8.0, 6.0, 0.0, 0.0, 0.9)
	c.b("wood").add_box(Vector3(26.6, 0.22, 15.0), Vector3(0.5, 0.45, 2.0), Color(0.42, 0.3, 0.22), 0.6)
	c.block(26.6, 15.0, 0.5, 2.0, 0.0, 0.0, 0.45)
	c.prop("bookshelf", 33.5, 12.4, 0.0, 0.9, 1.0)
	c.prop("bookshelf", 33.5, 17.4, 0.0, 0.9, 1.0)
	c.prop("cafeteria_table", 30.0, 15.0, 0.0, 0.9)
	c.prop("bench", 28.2, 17.4, 0.0, 0.9)
	c.prop("planter", 27.4, 12.8, 0.0, 0.9, 0.85)
	# high ceiling panel lights across the hall
	for lx in [13.5, 19.5, 25.5, 31.5]:
		for lz2 in [-7.5, 0.5, 8.0, 15.0]:
			c.light_panel(lx, lz2, H2, 2.4, 0.6)


static func _hallway(c: Ctx) -> void:
	var H: float = 4.2
	c.ceiling_h = H
	c.player_spawn = Vector3(-11.5, 0, 0)
	c.ally_spawns = [Vector3(-12.2, 0, 1.3), Vector3(-12.2, 0, -1.3), Vector3(-10.8, 0, 1.7), Vector3(-10.8, 0, -1.7)]
	c.bounds = Rect2(-14, -10, 48, 20)
	c.spawn_points = [Vector3(18.0, 0, -5.0), Vector3(24.0, 0, -5.0), Vector3(30.0, 0, -5.0), Vector3(18.0, 0, 0.0),
		Vector3(24.0, 0, 0.5), Vector3(30.0, 0, 0.0), Vector3(18.0, 0, 5.0), Vector3(24.0, 0, 5.0), Vector3(30.0, 0, 5.0), Vector3(-6, 0, 1.2), Vector3(-6, 0, -1.2), Vector3(-2.5, 0, 1.0), Vector3(-2.5, 0, -1.0),
		Vector3(1.5, 0, 1.2), Vector3(1.5, 0, -1.2), Vector3(4.5, 0, 0.8), Vector3(4.5, 0, -0.8),
		Vector3(8.5, 0, -3.4), Vector3(11.0, 0, -2.2), Vector3(8.6, 0, 2.8), Vector3(11.2, 0, 2.0),
		Vector3(12.5, 0, 0), Vector3(9.0, 0, 0)]
	# corridor x -14..6, z -2.6..2.6 ; atrium x 6..14, z -6..6
	c.b("floor_linoleum").add_floor(-14, 6, -2.6, 2.6, 0, WHITE, 0.5)
	c.b("floor_tile_blue").add_floor(6, 14, -6, 6, 0, WHITE, 0.5)
	c.ceiling(-14, 6, -2.6, 2.6, H)
	c.ceiling(6, 14, -6, 6, H)
	c.wall(-14.15, -2.6, -14.15, 2.6, 0, H, 0.3, WHITE)
	c.wall(-14, -2.75, 6, -2.75, 0, H, 0.3, WHITE)
	c.wall(-14, 2.75, 6, 2.75, 0, H, 0.3, WHITE)
	c.wall(6, -6.15, 6, -2.7, 0, H, 0.3, WHITE)
	c.wall(6, 2.7, 6, 6.15, 0, H, 0.3, WHITE)
	c.wall(6, -6.15, 14.15, -6.15, 0, H, 0.3, WHITE)
	c.wall(6, 6.15, 14.15, 6.15, 0, H, 0.3, WHITE)
	c.wainscot_z(2.56, -13.8, 5.8, -1, WAINSCOT, 1.1)
	c.wainscot_z(-2.56, -13.8, 5.8, 1, WAINSCOT, 1.1)
	c.prop("bulletin_board", -12.2, -2.56, 0.0, 2.2)
	c.prop("bulletin_board", -3.0, -2.56, 0.0, 2.2)
	c.prop("clock", 0.2, -2.56, 0.0, 3.35)
	# row of lockers along both corridor walls (decor breaks)
	for zside in [-1, 1]:
		for x in [-10.9, -8.2, -5.5, 3.6]:
			c.prop("locker_bank", x, zside * 2.38, 180.0 if zside < 0 else 0.0)
			c.block(x, zside * 2.38, 1.22, 0.52, 0.0, 0.0, 2.0)
	# water fountains & doors along the corridor
	c.prop("water_fountain", -6.8, -2.35, 0.0)
	c.prop("trash_can", 5.0, 2.25, 0.0)
	c.prop("bench", 1.2, 2.28, 0.0)
	c.prop("door", -13.84, 0.0, 90.0, 0.02)
	c.prop("door", 5.85, -1.9, 0.0, 0.02)
	# atrium dressing
	c.prop("trophy_case", 13.62, -1.6, 90.0)
	c.block(13.62, -1.6, 0.55, 1.65, 0.0, 0.0, 2.0)
	c.prop("trophy_case", 13.62, 0.2, 90.0)
	c.block(13.62, 0.2, 0.55, 1.65, 0.0, 0.0, 2.0)
	c.prop("vending_machine", 11.2, -5.55, 180.0)
	c.block(11.2, -5.55, 1.05, 0.85, 0.0, 0.0, 2.0)
	c.prop("vending_machine", 12.35, -5.55, 180.0)
	c.block(12.35, -5.55, 1.05, 0.85, 0.0, 0.0, 2.0)
	c.prop("cafeteria_table", 9.8, 3.6, 0.0)
	c.prop("bench", 8.0, -5.3, 180.0)
	c.prop("bench", 12.8, 5.35, 180.0)
	c.prop("planter", 7.2, -5.0, 0.0)
	c.block(7.2, -5.0, 1.0, 1.0, 0.0, 0.0, 0.9)
	c.prop("planter", 7.2, 5.0, 0.0)
	c.block(7.2, 5.0, 1.0, 1.0, 0.0, 0.0, 0.9)
	c.prop("bulletin_board", 13.84, 3.7, 90.0, 2.1)
	c.prop("clock", 9.6, -5.98, 0.0, 3.3)
	c.window_z(-5.98, 9.7, 2.3, 3.2, 1.5, 1)
	for x in [-11.0, -6.5, -2.0, 2.5]:
		c.light_panel(x, 0.0, H, 2.0, 0.5)
	for p in [Vector2(9.5, -2.8), Vector2(9.5, 2.8), Vector2(11.0, 0.0)]:
		c.light_panel(p.x, p.y, H, 2.2, 0.6)


# =====================================================================  OUTDOOR

	# ---- HALLWAY EXPANSION: Assembly Sports Hall (38x16 -> 65x27 m post-scale)
	var H3: float = 5.4
	c.b("floor_wood").add_floor(14, 34, -10, 10, 0.0, Color(0.86, 0.72, 0.52), 0.45)
	c.ceiling(14, 34, -10, 10, H3)
	c.wall(14, -10, 34, -10, 0, H3, 0.3, WHITE)
	c.wall(14, 10, 34, 10, 0, H3, 0.3, WHITE)
	c.wall(34, -10, 34, 10, 0, H3, 0.3, WHITE)
	c.wall(14.15, -10, 14.15, -6, 0, H3, 0.3, WHITE)
	c.wall(14.15, 6, 14.15, 10, 0, H3, 0.3, WHITE)
	c.wall(14.15, -6, 14.15, 6, H, H3, 0.3, WHITE)
	# court floor + paint
	c.b("floor_asphalt").add_floor(17, 30, -7.5, 7.5, 0.026, Color(0.86, 0.62, 0.38), 0.45)
	for e in [[Vector3(23.5, 0.033, -7.4), Vector3(13.0, 0.006, 0.12)], [Vector3(23.5, 0.033, 7.4), Vector3(13.0, 0.006, 0.12)],
			[Vector3(17.1, 0.033, 0), Vector3(0.12, 0.006, 14.8)], [Vector3(29.9, 0.033, 0), Vector3(0.12, 0.006, 14.8)],
			[Vector3(23.5, 0.033, 0), Vector3(13.0, 0.006, 0.10)]]:
		c.b("floor_asphalt").add_box(e[0], e[1], Color(0.96, 0.94, 0.84), 0.35)
	c.b("floor_asphalt").add_box(Vector3(18.6, 0.034, 0), Vector3(3.2, 0.006, 4.2), Color(0.35, 0.52, 0.86), 0.35)
	c.b("floor_asphalt").add_box(Vector3(28.4, 0.034, 0), Vector3(3.2, 0.006, 4.2), Color(0.82, 0.36, 0.32), 0.35)
	# hoops on the ends + bleachers on both flanks
	c.prop("basketball_hoop", 16.0, 0.0, 90.0, 0.0, 0.92)
	c.block(16.0, 0.0, 0.6, 0.6, 0.0, 0.0, 3.4)
	c.prop("basketball_hoop", 31.0, 0.0, -90.0, 0.0, 0.92)
	c.block(31.0, 0.0, 0.6, 0.6, 0.0, 0.0, 3.4)
	c.prop("bleachers", 23.5, -8.8, 0.0)
	c.block(23.5, -8.8, 8.0, 1.9, 0.0, 0.0, 1.5)
	c.prop("bleachers", 23.5, 8.8, 180.0)
	c.block(23.5, 8.8, 8.0, 1.9, 0.0, 0.0, 1.5)
	# assembly stage platform at the far end (0.6 m)
	c.b("wood").add_box(Vector3(32.8, 0.3, 0.0), Vector3(1.6, 0.6, 10.0), Color(0.44, 0.32, 0.22), 0.6)
	c.block(32.8, 0.0, 1.6, 10.0, 0.0, 0.0, 0.6)
	c.prop("bookshelf", 15.2, -8.8, 0.0, 0.0, 1.05)
	c.prop("bookshelf", 15.2, 8.8, 0.0, 0.0, 1.05)
	c.prop("planter", 32.0, -8.6, 0.0, 0.0, 0.9)
	c.prop("planter", 32.0, 8.6, 0.0, 0.0, 0.9)
	c.prop("trash_can", 15.4, 9.0, 0.0)
	for wx3 in [-6.0, 0.0, 6.0]:
		c.window_x(33.7, wx3, 2.8, 3.2, 1.7, -1)
		c.light_panel(18.0, wx3, H3, 2.3, 0.6)
		c.light_panel(24.0, wx3, H3, 2.3, 0.6)
		c.light_panel(30.0, wx3, H3, 2.3, 0.6)
	c.prop("clock", 23.5, 9.8, 180.0, 3.9)


static func _playground(c: Ctx) -> void:
	c.indoor = false
	c.params = OUTDOOR.duplicate()
	c.ceiling_h = 0.0
	c.player_spawn = Vector3(0, 0, 8.8)
	c.ally_spawns = [Vector3(-1.8, 0, 9.4), Vector3(1.8, 0, 9.4), Vector3(-2.6, 0, 10.0), Vector3(2.6, 0, 10.0)]
	c.bounds = Rect2(-18, -16, 40, 32)
	c.spawn_points = [Vector3(15.0, 0, -10.0), Vector3(19.5, 0, -8.0), Vector3(14.0, 0, 2.0), Vector3(19.0, 0, 6.0),
		Vector3(16.0, 0, 12.0), Vector3(-15.0, 0, -12.0), Vector3(-15.0, 0, 12.0), Vector3(-8, 0, -7), Vector3(8, 0, -7), Vector3(0, 0, -8.5), Vector3(-9, 0, -1.5), Vector3(9, 0, -1.5),
		Vector3(-9, 0, 4.5), Vector3(9, 0, 4.5), Vector3(-4, 0, -4), Vector3(4, 0, -4), Vector3(0, 0, -1), Vector3(0, 0, 3)]
	# grass yard + big asphalt pad
	c.b("floor_grass").add_floor(-24, 24, -22, 24, 0, WHITE, 0.35)
	c.b("floor_grass").add_floor(-18, 22, -16, 16, 0.012, Color(0.95, 1.0, 0.9), 0.35)
	# east blacktop: second half-court + four-square + tetherball
	c.b("floor_asphalt").add_floor(12.0, 21.5, -13.5, 13.5, 0.026, WHITE, 0.45)
	for e2 in [[Vector3(16.75, 0.031, -12.8), Vector3(9.5, 0.006, 0.12)], [Vector3(16.75, 0.031, 12.8), Vector3(9.5, 0.006, 0.12)],
			[Vector3(12.0, 0.031, 0), Vector3(0.12, 0.006, 25.6)], [Vector3(21.5, 0.031, 0), Vector3(0.12, 0.006, 25.6)],
			[Vector3(16.75, 0.031, 0), Vector3(9.5, 0.006, 0.10)]]:
		c.b("floor_asphalt").add_box(e2[0], e2[1], Color(0.95, 0.95, 0.85), 0.5)
	c.prop("basketball_hoop", 21.0, 0.0, -90.0, 0.0, 0.92)
	c.block(21.0, 0.0, 0.6, 0.6, 0.0, 0.0, 3.4)
	c.prop("bench", 16.75, 13.8, 180.0)
	c.prop("bench", 16.75, -13.8, 0.0)
	c.prop("trash_can", 12.6, -13.4, 0.0)
	c.tree(20.0, -14.2, 1.2)
	c.tree(20.0, 14.2, 1.25)
	c.b("floor_asphalt").add_floor(-7, 7, -7.5, 4.0, 0.026, WHITE, 0.45)
	# hopscotch & court paint (flat quads)
	var HC := [Color(0.95, 0.45, 0.4), Color(0.95, 0.8, 0.35), Color(0.45, 0.8, 0.92), Color(0.55, 0.85, 0.5), Color(0.8, 0.55, 0.9)]
	for i in range(5):
		var hx: float = -5.6 + (i % 2) * 0.7
		var hz: float = 2.3 - i * 0.75
		c.b("paper").add_box(Vector3(hx, 0.032, hz), Vector3(0.62, 0.006, 0.66), HC[i], 1.2)
	# painted border around the pad
	for e in [[Vector3(-7, 0.030, -7.5), Vector3(14, 0.006, 0.14)], [Vector3(-7, 0.030, 4.0), Vector3(14, 0.006, 0.14)],
			[Vector3(-7, 0.030, -1.75), Vector3(0.14, 0.006, 11.5)], [Vector3(7, 0.030, -1.75), Vector3(0.14, 0.006, 11.5)]]:
		c.b("floor_asphalt").add_box(e[0], e[1], Color(0.95, 0.95, 0.85), 0.5)
	# fence ring
	c.fence_ring(-17.8, -15.8, 21.8, 15.8, 1.8)
	# playground equipment & props
	c.prop("swing_set", -6.4, -5.6, 0.0, 0.0, 0.95)
	c.prop("swing_set", 6.2, -6.2, 180.0, 0.0, 0.95)
	c.prop("bike_rack", 0.0, -9.8, 0.0)
	c.prop("bench", -4.2, 9.6, 0.0)
	c.prop("bench", 4.2, 9.6, 0.0)
	c.prop("bench", 10.6, 3.0, -90.0)
	c.prop("trash_can", -2.6, 8.6, 0.0)
	c.prop("trash_can", 2.9, 8.5, 0.0)
	c.tree(-11.2, -9.2, 1.2)
	c.tree(11.2, -9.2, 1.25)
	c.tree(-11.4, 9.4, 1.15)
	c.tree(11.4, 9.3, 1.2)
	c.prop("planter", -10.6, -2.0, 0.0)
	c.block(-10.6, -2.0, 1.0, 1.0, 0.0, 0.0, 0.9)
	c.prop("planter", 10.6, 7.6, 0.0)
	c.block(10.6, 7.6, 1.0, 1.0, 0.0, 0.0, 0.9)
	# distant tree line / school silhouette outside the fence
	c.prop("tree", -17.0, -13.0, 30.0, 0.0, 1.8)
	c.prop("tree", 17.0, -12.0, 120.0, 0.0, 1.75)
	c.prop("tree", 18.0, 6.0, 200.0, 0.0, 1.6)
	c.prop("tree", -18.0, 5.0, 75.0, 0.0, 1.65)
	c.prop("tree", -15.0, 15.0, 15.0, 0.0, 1.7)
	c.prop("tree", 14.0, 15.5, 280.0, 0.0, 1.8)
	# low school building backdrop beyond the north fence
	c.b("wall_brick").add_box(Vector3(0, 3.4, -19.5), Vector3(42, 6.8, 1.2), Color(1, 1, 1), 0.4)
	c.b("wall_plaster").add_box(Vector3(0, 7.0, -19.5), Vector3(43, 0.6, 1.7), Color(0.5, 0.44, 0.4), 0.4)
	for i in range(9):
		c.window_z(-18.85, -18 + i * 4.5, 3.6, 2.4, 1.8, 1)
	c.b("wall_plaster").add_box(Vector3(0, 1.1, -18.85), Vector3(3.6, 2.2, 0.12), Color(0.5, 0.3, 0.2), 0.5)


static func _schoolyard(c: Ctx) -> void:
	c.indoor = false
	c.params = OUTDOOR.duplicate()
	c.params["fog_end"] = 115.0
	c.ceiling_h = 0.0
	c.player_spawn = Vector3(0, 0, 10.4)
	c.ally_spawns = [Vector3(-1.9, 0, 10.9), Vector3(1.9, 0, 10.9), Vector3(-2.9, 0, 11.6), Vector3(2.9, 0, 11.6)]
	c.bounds = Rect2(-17, -13, 42, 34)
	c.spawn_points = [Vector3(21.0, 0, -8.0), Vector3(21.0, 0, 0.0), Vector3(21.0, 0, 8.0), Vector3(21.0, 0, 16.0),
		Vector3(12.0, 0, 16.0), Vector3(0.0, 0, 16.0), Vector3(-12.0, 0, 16.0), Vector3(-12, 0, -9.5), Vector3(12, 0, -9.5), Vector3(0, 0, -10.5), Vector3(-12, 0, -5), Vector3(12, 0, -5),
		Vector3(0, 0, -5.5), Vector3(-12, 0, 0.5), Vector3(12, 0, 0.5), Vector3(-6, 0, -1), Vector3(6, 0, -1),
		Vector3(-7.5, 0, 6.5), Vector3(7.5, 0, 6.5), Vector3(0, 0, 4.0)]
	# wide grass and asphalt court
	c.b("floor_grass").add_floor(-30, 30, -16, 28, 0, WHITE, 0.25)
	c.b("floor_grass").add_floor(-17, 25, -13, 21, 0.012, Color(0.96, 1.0, 0.9), 0.3)
	# south/east extension: second practice court + bleachers
	c.b("floor_asphalt").add_floor(15.0, 24.5, -12.0, 12.0, 0.026, Color(0.94, 0.92, 0.86), 0.4)
	c.b("floor_asphalt").add_floor(-12.0, 12.0, 13.0, 20.0, 0.026, Color(0.86, 0.64, 0.42), 0.4)
	for e3 in [[Vector3(19.75, 0.031, -11.8), Vector3(9.3, 0.006, 0.12)], [Vector3(19.75, 0.031, 11.8), Vector3(9.3, 0.006, 0.12)],
			[Vector3(15.0, 0.031, 0), Vector3(0.12, 0.006, 23.6)], [Vector3(24.5, 0.031, 0), Vector3(0.12, 0.006, 23.6)],
			[Vector3(19.75, 0.031, 0), Vector3(9.3, 0.006, 0.10)], [Vector3(0, 0.031, 13.0), Vector3(23.8, 0.006, 0.12)],
			[Vector3(0, 0.031, 20.0), Vector3(23.8, 0.006, 0.12)], [Vector3(-11.8, 0.031, 16.5), Vector3(0.12, 0.006, 6.8)],
			[Vector3(11.8, 0.031, 16.5), Vector3(0.12, 0.006, 6.8)]]:
		c.b("floor_asphalt").add_box(e3[0], e3[1], Color(0.96, 0.94, 0.84), 0.35)
	c.prop("basketball_hoop", 24.0, 0.0, -90.0, 0.0, 0.92)
	c.block(24.0, 0.0, 0.6, 0.6, 0.0, 0.0, 3.4)
	c.prop("basketball_hoop", 0.0, 19.2, 0.0, 0.0, 0.92)
	c.block(0.0, 19.2, 0.6, 0.6, 0.0, 0.0, 3.4)
	c.prop("bleachers", 24.2, 16.5, -90.0)
	c.block(24.2, 16.5, 1.9, 4.0, 0.0, 0.0, 1.5)
	c.prop("bench", -15.4, 16.0, -90.0)
	c.prop("bench", -15.4, 18.0, -90.0)
	c.tree(23.5, -15.0, 1.3)
	c.tree(-16.0, 19.0, 1.25)
	c.b("floor_asphalt").add_floor(-11.5, 11.5, -8.5, 8.5, 0.026, WHITE, 0.35)
	# court markings
	for e in [[Vector3(0, 0.030, -8.4), Vector3(22, 0.006, 0.12)], [Vector3(0, 0.030, 8.4), Vector3(22, 0.006, 0.12)],
			[Vector3(-11.4, 0.030, 0), Vector3(0.12, 0.006, 16.8)], [Vector3(11.4, 0.030, 0), Vector3(0.12, 0.006, 16.8)],
			[Vector3(0, 0.030, 0), Vector3(22, 0.006, 0.10)]]:
		c.b("floor_asphalt").add_box(e[0], e[1], Color(0.96, 0.94, 0.84), 0.35)
	# painted keys at both hoops
	c.b("floor_asphalt").add_box(Vector3(0, 0.031, -6.4), Vector3(4.6, 0.006, 4.0), Color(0.35, 0.52, 0.86), 0.35)
	c.b("floor_asphalt").add_box(Vector3(0, 0.031, 6.4), Vector3(4.6, 0.006, 4.0), Color(0.82, 0.36, 0.32), 0.35)
	# perimeter fence
	c.fence_ring(-16.8, -12.8, 24.8, 20.8, 2.0)
	# school building facade behind the north fence
	c.b("wall_brick").add_box(Vector3(0, 4.4, -17.2), Vector3(40, 8.8, 1.4), WHITE, 0.35)
	c.b("wall_plaster").add_box(Vector3(0, 9.0, -17.2), Vector3(41, 0.7, 1.9), Color(0.46, 0.38, 0.34), 0.4)
	c.b("wall_plaster").add_box(Vector3(0, 2.2, -15.6), Vector3(4.2, 4.4, 0.5), Color(0.48, 0.3, 0.2), 0.5)
	c.b("floor_wood").add_box(Vector3(0, 0.1, -14.6), Vector3(5.2, 0.2, 1.8), Color(0.85, 0.8, 0.7), 0.5)
	for i in range(8):
		c.window_z(-16.45, -16.5 + i * 4.7, 4.6, 2.6, 2.2, 1)
		c.window_z(-16.45, -16.5 + i * 4.7, 7.4, 2.6, 2.0, 1)
	c.b("wall_plaster").add_box(Vector3(0, 6.1, -16.4), Vector3(6.0, 1.3, 0.16), Color(0.82, 0.2, 0.2), 0.4)
	c.b("paper").add_box(Vector3(0, 6.1, -16.28), Vector3(4.8, 0.7, 0.05), Color(0.96, 0.86, 0.5), 1.0)
	# hoops
	c.prop("basketball_hoop", 0.0, -11.6, 180.0, 0.0, 0.92)
	c.block(0.0, -11.6, 0.6, 0.6, 0.0, 0.0, 3.4)
	c.prop("basketball_hoop", 0.0, 11.8, 0.0, 0.0, 0.92)
	c.block(0.0, 11.8, 0.6, 0.6, 0.0, 0.0, 3.4)
	# bleachers on both flanks
	c.prop("bleachers", -14.2, -1.5, -90.0)
	c.block(-14.2, -1.5, 1.9, 3.1, 0.0, 0.0, 1.5)
	c.prop("bleachers", 14.2, -1.5, 90.0)
	c.block(14.2, -1.5, 1.9, 3.1, 0.0, 0.0, 1.5)
	# bike racks, benches, bins
	c.prop("bike_rack", -13.6, 8.0, 0.0)
	c.block(-13.6, 8.0, 3.2, 0.8, 0.0, 0.0, 1.0)
	c.prop("bench", 9.5, 10.4, 0.0)
	c.prop("bench", -9.5, 10.4, 0.0)
	c.prop("bench", -13.6, 4.2, -90.0)
	c.prop("trash_can", 10.9, 9.8, 0.0)
	c.prop("trash_can", -10.9, 9.8, 0.0)
	c.tree(-15.0, -10.6, 1.3)
	c.tree(15.0, -10.6, 1.25)
	c.tree(-15.2, 10.8, 1.15)
	c.tree(15.2, 10.8, 1.2)
	c.prop("planter", -15.0, 3.5, 0.0)
	c.block(-15.0, 3.5, 1.0, 1.0, 0.0, 0.0, 0.9)
	# outside-the-fence trees
	for t in [[-23, -8, 1.8], [23, -9, 1.9], [-24, 9, 1.65], [24, 8, 1.7], [-19, 18, 1.8], [18, 19, 1.75], [0, 21, 1.85]]:
		c.prop("tree", t[0], t[1], t[0] * 17.0, 0.0, t[2])


# =====================================================================  INTERIORS
static func _cafeteria(c: Ctx) -> void:
	# HAND-AUTHORED CAFETERIA v2: 60 x 42 m open-plan dining hall, serving line, patio, bleacher booth.
	var H: float = 5.0
	c.ceiling_h = H
	c.params["ambient_color"] = Color(0.52, 0.5, 0.52)
	c.params["fog_color"] = Color(0.68, 0.74, 0.78)
	c.params["fog_start"] = 22.0
	c.params["fog_end"] = 82.0
	c.player_spawn = Vector3(0, 0, 16.0)
	c.ally_spawns = [Vector3(-2.0, 0, 16.5), Vector3(2.0, 0, 16.5), Vector3(-3.2, 0, 17.2), Vector3(3.2, 0, 17.2)]
	c.bounds = Rect2(-30, -21, 60, 42)
	c.spawn_points = [
		Vector3(-20, 0, -9), Vector3(-8, 0, -11), Vector3(4, 0, -11), Vector3(16, 0, -9),
		Vector3(-22, 0, 0), Vector3(-8, 0, 1), Vector3(6, 0, 0), Vector3(20, 0, 1),
		Vector3(-20, 0, 9), Vector3(-6, 0, 10), Vector3(8, 0, 9), Vector3(16, 0, 8),
		Vector3(-13, 0, -5), Vector3(0, 0, -5), Vector3(12, 0, -4), Vector3(0, 0, 7),
		Vector3(25, 0, -7), Vector3(25, 0, 7),
	]
	# floors: base tile, checkered dining hall, patio, serving line
	# Depth-separated ground layers (camera near/far + PS1 vertex snap made 4-6 mm
	# offsets z-fight/flash at distance): base 0 cm, zone floors 2.6-3.2 cm, checker
	# accents 4.8 cm — all under the 6.5 cm ground-FX plane (GroundHeights).
	c.b("floor_linoleum").add_floor(-30, 30, -21, 21, 0.0, Color(0.76, 0.8, 0.84), 0.5)
	c.b("floor_linoleum").add_floor(-18, 20, -15, 12, 0.026, Color(0.95, 0.9, 0.8), 0.5)
	c.b("floor_wood").add_floor(21, 29.6, -12, 12, 0.030, Color(0.86, 0.72, 0.52), 0.45)
	c.b("floor_linoleum").add_floor(-28, 18, -20, -15, 0.032, Color(0.82, 0.88, 0.9), 0.5)
	# checker accents in dining hall (flat quads at 4.8 cm — no coplanar boxes)
	for ix in range(9):
		for iz in range(6):
			if (ix + iz) % 2 == 0:
				var cx: float = -14.0 + ix * 4.0
				var cz: float = -12.0 + iz * 4.0
				c.b("floor_linoleum").add_floor(cx - 1.95, cx + 1.95, cz - 1.95, cz + 1.95, 0.048, Color(0.88, 0.82, 0.74), 0.5)
	# shell
	c.ceiling(-30, 30, -21, 21, H)
	c.wall(-30.15, -21, 30.15, -21, 0, H, 0.3, WHITE)
	c.wall(-30.15, 21, 30.15, 21, 0, H, 0.3, WHITE)
	c.wall(-30.15, -21, -30.15, 21, 0, H, 0.3, WHITE)
	c.wall(30.15, -21, 30.15, 21, 0, H, 0.3, WHITE)
	# tiled lower wall band
	c.b("wall_tile").add_box(Vector3(-29.82, 1.3, 0), Vector3(0.08, 2.6, 41.6), Color(0.94, 1.0, 0.98), 0.6)
	c.b("wall_tile").add_box(Vector3(29.82, 1.3, 0), Vector3(0.08, 2.6, 41.6), Color(0.94, 1.0, 0.98), 0.6)
	c.b("wall_tile").add_box(Vector3(0, 1.3, -20.82), Vector3(59.6, 2.6, 0.08), Color(0.94, 1.0, 0.98), 0.6)
	c.b("wall_tile").add_box(Vector3(0, 1.3, 20.82), Vector3(59.6, 2.6, 0.08), Color(0.94, 1.0, 0.98), 0.6)
	# serving line north: long counter (solid, 1.05 m), trays, sneeze guard, menu boards
	var metal := Color(0.78, 0.82, 0.88)
	var wood := Color(0.86, 0.66, 0.42)
	c.b("metal").add_box(Vector3(-5.0, 0.52, -18.2), Vector3(42.0, 1.04, 1.1), metal, 0.7)
	c.block(-5.0, -18.2, 42.0, 1.1, 0.0, 0.0, 1.1)
	c.b("wood").add_box(Vector3(-5.0, 1.08, -18.2), Vector3(42.2, 0.1, 1.2), wood, 0.8)
	c.b("window_pane", GLOW).add_box(Vector3(-5.0, 1.72, -18.75), Vector3(40.0, 0.6, 0.1), Color(0.82, 0.92, 0.98), 1.0)
	for i in range(9):
		var sx: float = -23.0 + i * 4.6
		c.b("metal").add_box(Vector3(sx, 1.16, -18.1), Vector3(3.2, 0.06, 0.8), Color(0.9, 0.92, 0.95), 0.8)
		c.b("paper").add_box(Vector3(sx - 0.6, 1.22, -18.1), Vector3(1.0, 0.08, 0.5), Color(0.92, 0.55, 0.3), 1.0)
		c.b("paper").add_box(Vector3(sx + 0.7, 1.22, -18.1), Vector3(0.9, 0.1, 0.5), Color(0.5, 0.76, 0.42), 1.0)
	for i in range(8):
		var mx: float = -22.0 + i * 5.0
		c.b("paper").add_box(Vector3(mx, 3.4, -20.7), Vector3(3.4, 0.8, 0.14), Color(0.18, 0.2, 0.26), 1.0)
		c.b("paper").add_box(Vector3(mx, 3.56, -20.6), Vector3(2.6, 0.14, 0.04), Color(0.98, 0.82, 0.36), 1.0)
		c.b("paper").add_box(Vector3(mx - 0.3, 3.3, -20.6), Vector3(2.0, 0.09, 0.04), Color(0.92, 0.92, 0.88), 1.0)
	# dining tables: four rows, generous aisles (open route)
	for row in range(4):
		for col in range(4):
			var tx: float = -15.0 + col * 10.0
			var tz: float = -11.0 + row * 6.2
			c.prop("cafeteria_table", tx, tz, 0.0)
	# milk-crate / tray stack platforms near the middle-west (climbable route)
	var cratecols := [Color(0.88, 0.86, 0.78), Color(0.72, 0.78, 0.86), Color(0.86, 0.66, 0.56)]
	for i in range(3):
		var ch: float = 0.7 + i * 0.65
		var cx: float = 18.0
		var cz: float = -3.0 + i * 1.9
		c.b("wood").add_box(Vector3(cx, ch * 0.5, cz), Vector3(2.6, ch, 2.6), cratecols[i], 0.75)
		c.block(cx, cz, 2.6, 2.6, 0.0, 0.0, ch)
	# west bleacher booth (tiered seats, climbable)
	for t in range(3):
		var bx: float = -27.2 + t * 1.15
		var bh: float = 0.55 + t * 0.55
		c.b("wood").add_box(Vector3(bx, bh * 0.5, 2.0), Vector3(1.1, bh, 16.0), Color(0.26, 0.46, 0.8) if t % 2 == 0 else Color(0.3, 0.52, 0.86), 0.65)
		c.b("wood").add_box(Vector3(bx, bh + 0.04, 2.0), Vector3(1.15, 0.08, 16.0), Color(0.86, 0.82, 0.72), 0.7)
		c.block(bx, 2.0, 1.15, 16.0, 0.0, 0.0, bh + 0.08)
	# east patio: planters, benches, vending court, wall-jump pillars at corners
	for pz in [-9.0, -3.0, 3.0, 9.0]:
		c.prop("planter", 28.6, pz, 0.0, 0.0, 0.85)
	c.prop("bench", 25.0, -10.5, 90.0)
	c.prop("bench", 25.0, 10.5, -90.0)
	c.prop("vending_machine", 22.6, -17.5, 90.0)
	c.prop("vending_machine", 24.0, -17.5, 90.0)
	c.prop("water_fountain", 26.5, -16.5, 90.0)
	for pp in [Vector3(-28.0, 0, 17.5), Vector3(27.5, 0, 17.0)]:
		c.b("wall_plaster").add_box(Vector3(pp.x, 2.7, pp.z), Vector3(2.2, 5.4, 2.2), Color(0.74, 0.8, 0.88), 0.55)
		c.block(pp.x, pp.z, 2.2, 2.2, 0.0, 0.0, 5.4)
	# scatter: bins, storage, flags
	for tz in [-14.0, -4.0, 6.0, 15.0]:
		c.prop("trash_can", -19.2, tz)
		c.prop("trash_can", 19.2, tz)
	c.prop("flag", 0.0, 20.2, 0.0)
	# high windows & lights
	for z in [-14.0, -5.0, 4.0, 13.0]:
		c.window_x(-29.84, z, 3.4, 2.2, 1.6, 1)
		c.window_x(29.84, z, 3.4, 2.2, 1.6, -1)
	for p in [Vector2(-20, -6), Vector2(-6, -6), Vector2(8, -6), Vector2(20, -6), Vector2(-20, 8), Vector2(-6, 8), Vector2(8, 8), Vector2(20, 8), Vector2(25, 0)]:
		c.light_panel(p.x, p.y, H, 2.6, 0.55)


static func _art_room(c: Ctx) -> void:
	var H: float = 4.0
	c.params["ambient_color"] = Color(0.5, 0.5, 0.56)
	c.player_spawn = Vector3(0, 0, 6.2)
	c.ally_spawns = [Vector3(-1.7, 0, 6.6), Vector3(1.7, 0, 6.6), Vector3(-2.5, 0, 7.1), Vector3(2.5, 0, 7.1)]
	c.bounds = Rect2(-9, -10, 38, 22)
	c.spawn_points = [Vector3(14.0, 0, -4.5), Vector3(20.0, 0, -4.5), Vector3(26.0, 0, -4.5), Vector3(15.0, 0, 3.8),
		Vector3(21.0, 0, 3.8), Vector3(26.5, 0, 4.0), Vector3(13.5, 0, 10.8), Vector3(19.5, 0, 10.8), Vector3(25.0, 0, 10.8), Vector3(-6.8, 0, -5.2), Vector3(6.8, 0, -5.2), Vector3(0, 0, -5.6), Vector3(-6.8, 0, -1.4), Vector3(6.8, 0, -1.4),
		Vector3(0, 0, -1.4), Vector3(-6.4, 0, 2.8), Vector3(6.4, 0, 2.8), Vector3(-3.0, 0, 3.6), Vector3(3.0, 0, 3.6)]
	c.b("floor_wood").add_floor(-9, 9, -7.5, 7.5, 0, Color(1.0, 0.96, 0.88), 0.45)
	# paint splats on the floor (fun flat shapes)
	var paints := [Color(0.9, 0.3, 0.28), Color(0.25, 0.55, 0.86), Color(0.96, 0.78, 0.25), Color(0.62, 0.38, 0.82), Color(0.3, 0.72, 0.48)]
	var splat_pos := [Vector2(-2.2, 1.7), Vector2(3.6, -2.9), Vector2(-5.2, 4.0), Vector2(5.8, 3.8), Vector2(1.2, -5.4), Vector2(-0.6, -0.2)]
	for i in range(splat_pos.size()):
		var sp: Vector2 = splat_pos[i]
		var pc: Color = paints[i % paints.size()]
		c.b("paper").add_box(Vector3(sp.x, 0.007, sp.y), Vector3(1.25, 0.006, 0.8), pc, 1.5)
		c.b("paper").add_box(Vector3(sp.x + 0.7, 0.008, sp.y + 0.3), Vector3(0.45, 0.006, 0.4), pc, 1.5)
		c.b("paper").add_box(Vector3(sp.x - 0.55, 0.008, sp.y - 0.38), Vector3(0.32, 0.006, 0.3), pc, 1.5)
	c.ceiling(-9, 9, -7.5, 7.5, H)
	c.wall(-9.15, -7.5, 9.15, -7.5, 0, H, 0.3, WHITE)
	c.wall(-9.15, 7.5, 9.15, 7.5, 0, H, 0.3, WHITE)
	c.wall(-9.15, -7.5, -9.15, 7.5, 0, H, 0.3, WHITE)
	c.wall(9.15, -7.5, 9.15, 7.5, 0, H, 0.3, WHITE)
	c.wainscot_x(-8.84, -7.3, 7.3, 1, Color(0.86, 0.7, 0.5), 1.15)
	c.wainscot_x(8.84, -7.3, 7.3, -1, Color(0.86, 0.7, 0.5), 1.15)
	c.window_x(-8.84, -4.2, 2.25, 2.8, 1.55, 1)
	c.window_x(-8.84, 0.0, 2.25, 2.8, 1.55, 1)
	c.window_x(-8.84, 4.2, 2.25, 2.8, 1.55, 1)
	c.window_z(-7.34, -4.0, 2.35, 2.6, 1.4, 1)
	c.window_z(-7.34, 4.0, 2.35, 2.6, 1.4, 1)
	# sink + supply shelves along the back wall
	c.b("metal").add_box(Vector3(0, 0.48, -7.05), Vector3(6.4, 0.96, 0.7), Color(0.78, 0.84, 0.9), 0.7)
	c.block(0, -7.05, 6.4, 0.75, 0.0, 0.0, 1.1)
	c.b("wood").add_box(Vector3(0, 1.0, -7.05), Vector3(6.5, 0.08, 0.8), Color(0.78, 0.58, 0.36), 0.8)
	for cx in [-7.9, 7.9]:
		c.prop("bookshelf", cx, -7.05, 180.0)
		c.block(cx, -7.05, 1.45, 0.5, 0.0, 0.0, 2.0)
	# easels and work tables
	for e in [[-5.6, -2.6, 20.0], [-0.6, -3.3, -12.0], [5.2, -2.8, 165.0], [-5.4, 0.7, -25.0], [5.4, 0.6, 24.0]]:
		c.prop("art_easel", e[0], e[1], e[2])
	c.prop("cafeteria_table", 0.0, 0.8, 0.0, 0.0, 0.82)
	c.prop("teacher_desk", -2.8, 3.4, 180.0)
	c.prop("teacher_desk", 2.8, 3.4, 180.0)
	c.prop("trash_can", 8.3, 6.9, 0.0)
	c.prop("planter", 8.35, -6.6, 0.0)
	c.block(8.35, -6.6, 0.95, 0.95, 0.0, 0.0, 0.9)
	c.prop("clock", 0.0, -7.3, 0.0, 3.45)
	for p in [Vector2(-4.5, -4.5), Vector2(4.5, -4.5), Vector2(-4.5, 2.0), Vector2(4.5, 2.0), Vector2(0, -0.6)]:
		c.light_panel(p.x, p.y, H, 2.0, 0.55)



	# ---- ART WING EXPANSION: large sculpture studio (25x21 -> 53x31 m post-scale)
	_east_wing(c, 9.0, -7.5, 7.5, 29.0, -10.0, 12.0, 4.6, "floor_wood", Color(0.92, 0.88, 0.8), 0.45, WHITE)
	c.wall(9.0, -7.5, 9.0, 7.5, H, 4.6, 0.3, WHITE)
	c.b("floor_tile_blue").add_floor(12.0, 27.0, -8.5, 10.0, 0.026, Color(0.84, 0.88, 0.92), 0.5)
	c.window_x(28.7, -6.0, 2.6, 3.0, 1.6, -1)
	c.window_x(28.7, 0.0, 2.6, 3.0, 1.6, -1)
	c.window_x(28.7, 6.0, 2.6, 3.0, 1.6, -1)
	for wz2 in [-7.0, 0.0, 7.0]:
		c.light_panel(13.0, wz2, 4.6, 2.2, 0.6)
		c.light_panel(19.5, wz2, 4.6, 2.2, 0.6)
		c.light_panel(25.5, wz2, 4.6, 2.2, 0.6)
	# sculpture plinths with coloured clay blocks
	var plinth_cols := [Color(0.86, 0.36, 0.3), Color(0.3, 0.56, 0.86), Color(0.94, 0.78, 0.3), Color(0.62, 0.38, 0.82)]
	for i in range(4):
		var px: float = 13.5 + i * 3.8
		c.b("wood").add_box(Vector3(px, 0.45, -8.2), Vector3(1.3, 0.9, 1.3), Color(0.72, 0.62, 0.48), 0.6)
		c.block(px, -8.2, 1.3, 1.3, 0.0, 0.0, 0.9)
		c.b("paper").add_box(Vector3(px, 1.35, -8.2), Vector3(0.7, 0.85, 0.7), plinth_cols[i], 1.2)
	# long worktables + easels across the middle
	for tx2 in [13.0, 19.0, 25.0]:
		c.prop("cafeteria_table", tx2, 1.0, 90.0, 0.0, 1.35)
		c.prop("cafeteria_table", tx2, 8.0, 90.0, 0.0, 1.35)
	for ex2 in [11.5, 15.2, 21.5, 27.5]:
		c.prop("art_easel", ex2, -4.6, 15.0 if ex2 < 20.0 else -20.0)
	# kiln + supply racks along the far wall
	c.b("metal").add_box(Vector3(27.6, 1.0, -8.4), Vector3(2.4, 2.0, 1.6), Color(0.6, 0.62, 0.68), 0.8)
	c.block(27.6, -8.4, 2.4, 1.6, 0.0, 0.0, 2.0)
	for bx2 in [-8.2, -6.6]:
		c.prop("bookshelf", 28.4, bx2, -90.0, 0.0, 1.1)
		c.block(28.4, bx2, 0.6, 1.5, 0.0, 0.0, 2.0)
	c.prop("planter", 11.2, 10.4, 0.0, 0.0, 0.95)
	c.block(11.2, 10.4, 1.0, 1.0, 0.0, 0.0, 0.9)
	c.prop("bulletin_board", 28.84, 8.6, -90.0, 2.2)
	c.prop("trash_can", 27.0, 10.8, 0.0)


static func _gym(c: Ctx) -> void:
	# HAND-AUTHORED GYM v2 (world units, LAYOUT_SCALE 1.0): 72 x 48 m
	# Main championship court (centre) + auxiliary mat room (west) + locker corridor (south)
	# + assembly stage (east) with tiered bleacher routes, a north catwalk and wall-jump pillars.
	var H: float = 7.2
	c.ceiling_h = H
	c.params["ambient_color"] = Color(0.5, 0.48, 0.52)
	c.params["fog_color"] = Color(0.6, 0.66, 0.74)
	c.params["fog_start"] = 24.0
	c.params["fog_end"] = 92.0
	c.player_spawn = Vector3(0, 0, 11.0)
	c.ally_spawns = [Vector3(-2.2, 0, 11.5), Vector3(2.2, 0, 11.5), Vector3(-3.6, 0, 12.2), Vector3(3.6, 0, 12.2)]
	c.bounds = Rect2(-36, -24, 72, 48)
	c.spawn_points = [
		Vector3(-10, 0, -12), Vector3(8, 0, -12), Vector3(-4, 0, 2), Vector3(10, 0, 4),
		Vector3(18, 0, -8), Vector3(18, 0, 9), Vector3(30, 0, 0), Vector3(28, 0, -9),
		Vector3(-24, 0, -16), Vector3(-30, 0, -14), Vector3(-22, 0, -3), Vector3(-31, 0, 2),
		Vector3(-24, 0, 3), Vector3(-12, 0, 8), Vector3(6, 0, 8), Vector3(14, 0, -2),
		Vector3(26, 0, 10), Vector3(-10, 0, 19), Vector3(16, 0, 19),
	]
	# ---- floors: base hardwood + three zone reads
	c.b("floor_wood").add_floor(-36, 36, -24, 24, 0.0, Color(0.96, 0.88, 0.72), 0.42)
	c.b("floor_wood").add_floor(-16, 24, -17, 15, 0.004, Color(1.0, 0.95, 0.82), 0.42)
	c.b("floor_tile_blue").add_floor(-36, -16, -24, 6, 0.006, Color(0.72, 0.8, 0.92), 0.5)
	c.b("floor_linoleum").add_floor(-16, 36, 15, 24, 0.006, Color(0.9, 0.9, 0.86), 0.5)
	c.b("floor_wood").add_floor(24, 36, -12, 12, 0.008, Color(0.82, 0.62, 0.42), 0.45)
	# main court paint
	c.b("floor_wood").add_box(Vector3(4, 0.012, -1), Vector3(36.0, 0.006, 0.18), Color(0.96, 0.95, 0.9), 0.42)
	c.b("floor_wood").add_box(Vector3(-10.5, 0.013, -1), Vector3(0.18, 0.006, 27.0), Color(0.96, 0.95, 0.9), 0.42)
	c.b("floor_wood").add_box(Vector3(18.5, 0.013, -1), Vector3(0.18, 0.006, 27.0), Color(0.96, 0.95, 0.9), 0.42)
	c.b("floor_wood").add_box(Vector3(-5.2, 0.013, -1), Vector3(6.0, 0.006, 6.0), Color(0.84, 0.28, 0.26), 0.42)
	c.b("floor_wood").add_box(Vector3(13.4, 0.013, -1), Vector3(6.0, 0.006, 6.0), Color(0.26, 0.48, 0.84), 0.42)
	c.b("floor_wood").add_box(Vector3(4, 0.015, -1), Vector3(4.4, 0.006, 4.4), Color(0.28, 0.54, 0.9), 0.42)
	c.b("floor_wood").add_box(Vector3(4, 0.017, -1), Vector3(2.2, 0.006, 2.2), Color(0.95, 0.82, 0.3), 0.42)
	# aux mat markings
	for i in range(3):
		c.b("floor_tile_blue").add_box(Vector3(-26, 0.012, -14.0 + i * 10.0), Vector3(17.0, 0.006, 0.16), Color(0.94, 0.94, 0.9), 0.5)
	# ---- shell
	c.ceiling(-36, 36, -24, 24, H)
	c.wall(-36.15, -24, 36.15, -24, 0, H, 0.3, Color(0.9, 0.95, 1.0), "wall_plaster_blue")
	c.wall(-36.15, 24, 36.15, 24, 0, H, 0.3, Color(0.9, 0.95, 1.0), "wall_plaster_blue")
	c.wall(-36.15, -24, -36.15, 24, 0, H, 0.3, Color(0.9, 0.95, 1.0), "wall_plaster_blue")
	c.wall(36.15, -24, 36.15, 24, 0, H, 0.3, Color(0.9, 0.95, 1.0), "wall_plaster_blue")
	# open-plan zones: low corner divider stubs only (no full walls — AI and players both need sightlines)
	for stub in [Vector2(-16, -22.0), Vector2(-16, 4.0), Vector2(-11.0, 15.0), Vector2(31.5, 15.0)]:
		c.b("wall_plaster").add_box(Vector3(stub.x, 0.65, stub.y), Vector3(0.4, 1.3, 3.0), Color(0.88, 0.9, 0.96), 0.55)
		c.block(stub.x, stub.y, 0.4, 3.0, 0.0, 0.0, 1.3)
	# wall safety pads (main court)
	var pad := Color(0.24, 0.44, 0.78)
	c.b("fabric").add_box(Vector3(4, 1.3, -16.78), Vector3(39.0, 2.4, 0.12), pad, 0.6)
	c.b("fabric").add_box(Vector3(4, 1.3, 14.78), Vector3(39.0, 2.4, 0.12), pad, 0.6)
	c.b("fabric").add_box(Vector3(-15.78, 1.3, -4), Vector3(0.12, 2.4, 21.0), pad, 0.6)
	# banners high on north wall
	var bcols := [Color(0.86, 0.2, 0.22), Color(0.95, 0.78, 0.26), Color(0.22, 0.42, 0.82), Color(0.24, 0.62, 0.4), Color(0.72, 0.36, 0.78), Color(0.92, 0.52, 0.2)]
	for i in range(6):
		c.b("paper").add_box(Vector3(-10.0 + i * 5.5, 5.6, -23.78), Vector3(2.4, 1.6, 0.08), bcols[i], 1.0)
		c.b("paper").add_box(Vector3(-10.0 + i * 5.5, 5.85, -23.72), Vector3(1.3, 0.22, 0.04), Color(0.98, 0.94, 0.8), 1.0)
	# ---- tiered bleachers along main court west side (climbable steps, top 2.0 m)
	for t in range(4):
		var bx: float = -15.2 + t * 1.0
		var bh: float = 0.5 + t * 0.5
		var colb: Color = Color(0.52, 0.38, 0.26) if t % 2 == 0 else Color(0.6, 0.45, 0.31)
		c.b("wood").add_box(Vector3(bx, bh * 0.5, -4.0), Vector3(0.96, bh, 18.0), colb, 0.65)
		c.b("wood").add_box(Vector3(bx, bh + 0.04, -4.0), Vector3(1.0, 0.08, 18.0), Color(0.86, 0.82, 0.72), 0.7)
		c.block(bx, -4.0, 1.0, 18.0, 0.0, 0.0, bh + 0.08)
	# west glass backboard / hoop mounted over the bleachers? keep main hoops at ends
	c.prop("basketball_hoop", 4.0, -16.2, 180.0, 0.0, 1.0)
	c.prop("basketball_hoop", 4.0, 13.8, 0.0, 0.0, 1.0)
	# ---- north catwalk: reached from bleacher top by double-jump/mantle (height 3.4 m)
	c.b("wood").add_box(Vector3(4.0, 3.4, -15.6), Vector3(21.0, 0.26, 1.8), Color(0.78, 0.6, 0.4), 0.7)
	c.b("wood").add_box(Vector3(4.0, 1.7, -16.45), Vector3(21.0, 3.4, 0.12), Color(0.3, 0.34, 0.4), 0.7)
	c.block(4.0, -15.6, 21.0, 1.8, 0.0, 3.27, 3.53)
	for px2 in [-6.0, 0.2, 6.4, 13.0]:
		c.b("wood").add_box(Vector3(px2, 3.9, -16.2), Vector3(0.16, 1.0, 1.8), Color(0.32, 0.36, 0.42), 0.7)
	# ---- east assembly stage with two steps and curtain wall
	c.b("wood").add_box(Vector3(30.0, 0.6, 0.0), Vector3(12.0, 1.2, 22.0), Color(0.78, 0.58, 0.38), 0.55)
	c.b("wood").add_box(Vector3(24.4, 0.3, 0.0), Vector3(1.2, 0.6, 12.0), Color(0.8, 0.62, 0.42), 0.55)
	c.block(30.0, 0.0, 12.0, 22.0, 0.0, 0.0, 1.2)
	c.block(24.4, 0.0, 1.2, 12.0, 0.0, 0.0, 0.6)
	c.prop("podium", 32.2, 0.0, 90.0, 1.2, 1.0)
	c.b("fabric").add_box(Vector3(35.7, 3.6, 0.0), Vector3(0.2, 4.6, 22.0), Color(0.56, 0.16, 0.22), 0.7)
	# ---- auxiliary mat room (west): stacked wrestling mats (platforms) + wall-jump pillars
	var matcols := [Color(0.24, 0.44, 0.8), Color(0.82, 0.32, 0.28), Color(0.24, 0.58, 0.44)]
	for i in range(3):
		var mh: float = 0.7 + i * 0.7
		var ms: float = 4.2 - i * 1.0
		var mx: float = -27.0 + i * 2.0
		var mz: float = -13.0 + i * 2.0
		c.b("fabric").add_box(Vector3(mx, mh * 0.5, mz), Vector3(ms, mh, ms), matcols[i], 0.7)
		c.block(mx, mz, ms, ms, 0.0, 0.0, mh)
	for pp in [Vector3(-31.5, 0, 1.0), Vector3(-20.5, 0, -19.5)]:
		c.b("wall_plaster").add_box(Vector3(pp.x, 2.8, pp.z), Vector3(2.4, 5.6, 2.4), Color(0.74, 0.8, 0.88), 0.55)
		c.block(pp.x, pp.z, 2.4, 2.4, 0.0, 0.0, 5.6)
	# ---- locker corridor (south): lockers, benches, equipment
	for li in range(8):
		c.prop("locker_bank", -11.0 + li * 5.4, 23.3, 180.0)
	for bi in [-8.0, 4.0, 20.0]:
		c.prop("bench", bi, 16.5, 0.0)
	c.prop("vending_machine", 28.0, 23.2, 180.0)
	c.prop("trash_can", 12.0, 23.2)
	c.prop("water_fountain", -14.2, 22.8, 90.0)
	c.prop("flag", -34.5, 21.0, 0.0)
	# aux room props
	c.prop("bench", -34.6, -8.0, 90.0)
	c.prop("bench", -34.6, 2.0, 90.0)
	c.prop("planter", -17.2, -21.5, 0.0, 0.0, 0.85)
	c.prop("trophy_case", -35.4, 4.8, 90.0)
	# high windows & light panels
	for z in [-14.0, -6.0, 2.0, 10.0]:
		c.window_x(35.84, z, 3.6, 2.4, 1.4, -1)
	for p in [Vector2(-8, -8), Vector2(4, -8), Vector2(16, -8), Vector2(-8, 6), Vector2(4, 6), Vector2(16, 6), Vector2(-26, -10), Vector2(-26, 1), Vector2(4, 19), Vector2(22, 19)]:
		c.light_panel(p.x, p.y, H, 2.6, 0.55)


static func _library(c: Ctx) -> void:
	# HAND-AUTHORED LIBRARY v2: 64 x 44 m, multi-level stacks + reading pit + balcony route.
	var H: float = 5.8
	c.ceiling_h = H
	c.params["ambient_color"] = Color(0.58, 0.54, 0.47)
	c.params["fog_color"] = Color(0.58, 0.54, 0.48)
	c.params["fog_start"] = 22.0
	c.params["fog_end"] = 86.0
	c.player_spawn = Vector3(0, 0, 17.5)
	c.ally_spawns = [Vector3(-2.1, 0, 18.0), Vector3(2.1, 0, 18.0), Vector3(-3.4, 0, 18.8), Vector3(3.4, 0, 18.8)]
	c.bounds = Rect2(-32, -22, 64, 44)
	c.spawn_points = [
		Vector3(-20, 0, -12), Vector3(-8, 0, -14), Vector3(4, 0, -14), Vector3(16, 0, -12),
		Vector3(-24, 0, 0), Vector3(-10, 0, 2), Vector3(6, 0, 1), Vector3(22, 0, 2),
		Vector3(-20, 0, 10), Vector3(-8, 0, 11), Vector3(8, 0, 10), Vector3(20, 0, 11),
		Vector3(-14, 0, -4), Vector3(-2, 0, -5), Vector3(12, 0, -4), Vector3(0, 0, 6),
		Vector3(27, 0, -8), Vector3(27, 0, 8),
	]
	c.b("floor_carpet").add_floor(-32, 32, -22, 22, 0.0, Color(0.62, 0.46, 0.36), 0.42)
	c.b("floor_wood").add_floor(-22, 22, -16, 14, 0.005, Color(0.82, 0.68, 0.48), 0.45)
	c.b("floor_tile_blue").add_floor(-31, -22, -12, 12, 0.005, Color(0.74, 0.82, 0.9), 0.5)
	c.b("floor_wood").add_floor(22, 31, -12, 12, 0.005, Color(0.68, 0.52, 0.36), 0.45)
	# reading pit: sunken-looking rug + concentric steps (walkable)
	c.b("floor_carpet").add_floor(-7, 7, -7, 5, 0.010, Color(0.56, 0.24, 0.26), 0.4)
	for rr in [7.4, 5.6, 3.8]:
		c.b("wood").add_box(Vector3(0, 0.03, -1), Vector3(rr, 0.06, 0.22), Color(0.86, 0.74, 0.52), 0.6)
		c.b("wood").add_box(Vector3(-rr * 0.5, 0.03, -1), Vector3(0.22, 0.06, rr * 0.55), Color(0.86, 0.74, 0.52), 0.6)
		c.b("wood").add_box(Vector3(rr * 0.5, 0.03, -1), Vector3(0.22, 0.06, rr * 0.55), Color(0.86, 0.74, 0.52), 0.6)
	# shell
	c.ceiling(-32, 32, -22, 22, H)
	c.wall(-32.15, -22, 32.15, -22, 0, H, 0.3, Color(0.88, 0.8, 0.68), "wall_plaster")
	c.wall(-32.15, 22, 32.15, 22, 0, H, 0.3, Color(0.88, 0.8, 0.68), "wall_plaster")
	c.wall(-32.15, -22, -32.15, 22, 0, H, 0.3, Color(0.84, 0.74, 0.62), "wall_brick")
	c.wall(32.15, -22, 32.15, 22, 0, H, 0.3, Color(0.84, 0.74, 0.62), "wall_brick")
	# tall book stacks (solid pillars) + low stacks arranged in open rows
	var woodc := Color(0.52, 0.34, 0.22)
	for sx in [-24.0, -12.0, 12.0, 24.0]:
		for sz in [-10.0, -2.0, 6.0]:
			if sx > 0 and sz > 0 and sx > 20:
				continue
			c.prop("bookshelf", sx, sz, 0.0 if sx < 0 else 180.0)
	# wall-jump ladder shafts: 2 tall closed stacks (5.6 m) at back corners
	for pp in [Vector3(-28.0, 0, -18.0), Vector3(28.0, 0, -18.0), Vector3(-28.0, 0, 17.0)]:
		c.b("wood").add_box(Vector3(pp.x, 2.8, pp.z), Vector3(2.6, 5.6, 2.6), Color(0.46, 0.3, 0.2), 0.7)
		c.block(pp.x, pp.z, 2.6, 2.6, 0.0, 0.0, 5.6)
		for ly in range(5):
			c.b("wood").add_box(Vector3(pp.x + (1.34 if pp.x < 0 else -1.34), 0.8 + ly * 1.0, pp.z), Vector3(0.08, 0.14, 1.2), Color(0.86, 0.74, 0.52), 0.8)
	# north balcony catwalk along wall (height 2.8 m), reached via stepped study-box platforms
	c.b("wood").add_box(Vector3(-8.0, 2.8, -20.0), Vector3(42.0, 0.22, 2.2), Color(0.74, 0.54, 0.34), 0.65)
	c.b("wood").add_box(Vector3(-8.0, 1.4, -21.02), Vector3(42.0, 2.8, 0.12), Color(0.4, 0.28, 0.2), 0.7)
	c.block(-8.0, -20.0, 42.0, 2.2, 0.0, 2.69, 2.91)
	for bx in [-24.0, -16.0, -8.0, 0.0, 8.0]:
		c.b("wood").add_box(Vector3(bx, 3.35, -20.6), Vector3(0.14, 0.9, 1.8), Color(0.44, 0.3, 0.2), 0.7)
	# step platforms to balcony near east end (0.9 / 1.7 / 2.5)
	for i in range(3):
		var bh: float = 0.9 + i * 0.82
		var bx2: float = 18.0 - i * 2.0
		var bz2: float = -15.0 - i * 1.5
		c.b("wood").add_box(Vector3(bx2, bh * 0.5, bz2), Vector3(2.6, bh, 2.6), Color(0.58 + 0.05 * i, 0.4, 0.26), 0.65)
		c.block(bx2, bz2, 2.6, 2.6, 0.0, 0.0, bh)
	# south balcony bridge shorter (height 2.4) reached from west stacks
	c.b("wood").add_box(Vector3(-20.0, 2.4, 18.5), Vector3(18.0, 0.22, 2.0), Color(0.74, 0.54, 0.34), 0.65)
	c.block(-20.0, 18.5, 18.0, 2.0, 0.0, 2.29, 2.51)
	for i in range(2):
		var sh: float = 1.15 + i * 1.05
		c.b("wood").add_box(Vector3(-10.5 - i * 2.0, sh * 0.5, 15.5 - i * 1.2), Vector3(2.4, sh, 2.4), Color(0.58, 0.4, 0.26), 0.65)
		c.block(-10.5 - i * 2.0, 15.5 - i * 1.2, 2.4, 2.4, 0.0, 0.0, sh)
	# reading tables & study nooks (open aisles)
	for tz in [-9.0, -1.0, 7.0]:
		for tx in [-16.0, -5.0, 7.0, 16.0]:
			if absf(tx) < 7 and tz < 0:
				continue
			c.prop("cafeteria_table", tx, tz, 0.0)
			c.prop("desk", tx - 1.4, tz, 90.0)
			c.prop("desk", tx + 1.4, tz, -90.0)
	# west study nooks (carrels) and east reference desk
	for nz in [-8.0, -2.0, 4.0, 10.0]:
		c.b("wood").add_box(Vector3(-27.5, 0.6, nz), Vector3(4.0, 1.2, 0.3), Color(0.52, 0.34, 0.22), 0.7)
		c.block(-27.5, nz, 4.0, 0.3, 0.0, 0.0, 1.2)
		c.prop("desk", -26.0, nz + 1.3, 0.0)
	c.b("wood").add_box(Vector3(27.0, 0.55, 0.0), Vector3(2.0, 1.1, 9.0), Color(0.48, 0.32, 0.2), 0.7)
	c.block(27.0, 0.0, 2.0, 9.0, 0.0, 0.0, 1.1)
	c.prop("trophy_case", 30.6, -3.0, 0.0)
	c.prop("flag", 30.0, 9.0, 0.0)
	c.prop("planter", -8.0, 16.0, 0.0, 0.0, 0.85)
	c.prop("planter", 8.0, 16.0, 0.0, 0.0, 0.85)
	# reading rugs break up the big dark floor pools seen in campaign screenshots
	c.b("floor_carpet").add_floor(-21.0, -13.0, 7.5, 12.5, 0.032, Color(0.46, 0.24, 0.26), 0.5)
	c.b("floor_carpet").add_floor(10.0, 19.0, 7.5, 12.5, 0.032, Color(0.28, 0.34, 0.48), 0.5)
	c.b("floor_carpet").add_floor(-20.0, -13.0, -14.5, -11.0, 0.032, Color(0.34, 0.38, 0.28), 0.5)
	c.prop("trash_can", 12.0, 14.5)
	c.prop("trash_can", -12.0, 14.5)
	# tall arched windows + warm lights
	for z in [-14.0, -6.0, 2.0, 10.0]:
		c.window_x(31.84, z, 3.8, 3.0, 1.4, -1)
		c.window_x(-31.84, z, 3.4, 2.6, 1.4, 1)
	for p in [Vector2(-18, -8), Vector2(-6, -8), Vector2(8, -8), Vector2(20, -8), Vector2(-18, 6), Vector2(-6, 6), Vector2(8, 6), Vector2(20, 6), Vector2(27, 0), Vector2(-27, 0)]:
		c.light_panel(p.x, p.y, H, 2.4, 0.5)


static func _computer_lab(c: Ctx) -> void:
	var H: float = 4.0
	c.ceiling_h = H
	c.params["ambient_color"] = Color(0.4, 0.48, 0.58)
	c.params["fog_color"] = Color(0.5, 0.62, 0.72)
	c.params["sun_color"] = Color(0.86, 0.95, 1.0)
	c.player_spawn = Vector3(0, 0, 6.0)
	c.ally_spawns = [Vector3(-1.7, 0, 6.4), Vector3(1.7, 0, 6.4), Vector3(-2.5, 0, 7.0), Vector3(2.5, 0, 7.0)]
	c.bounds = Rect2(-10, -10, 40, 22)
	c.spawn_points = [Vector3(14.0, 0, -4.5), Vector3(20.0, 0, -4.5), Vector3(26.0, 0, -4.5), Vector3(14.0, 0, -1.0),
		Vector3(20.0, 0, 0.0), Vector3(26.0, 0, -1.5), Vector3(14.0, 0, 9.0), Vector3(20.0, 0, 9.0), Vector3(26.0, 0, 9.0), Vector3(-7.5, 0, -5.6), Vector3(7.5, 0, -5.6), Vector3(0, 0, -5.8), Vector3(-7.5, 0, -2.2), Vector3(7.5, 0, -2.2),
		Vector3(0, 0, -2.2), Vector3(-7.5, 0, 1.8), Vector3(7.5, 0, 1.8), Vector3(0, 0, 1.6), Vector3(-3.6, 0, 4.0), Vector3(3.6, 0, 4.0)]
	c.b("floor_carpet").add_floor(-10, 10, -7.5, 7.5, 0, Color(0.8, 0.9, 1.0), 0.5)
	c.ceiling(-10, 10, -7.5, 7.5, H)
	c.wall(-10.15, -7.5, 10.15, -7.5, 0, H, 0.3, Color(0.92, 0.97, 1.0), "wall_plaster_blue")
	c.wall(-10.15, 7.5, 10.15, 7.5, 0, H, 0.3, Color(0.92, 0.97, 1.0), "wall_plaster_blue")
	c.wall(-10.15, -7.5, -10.15, 7.5, 0, H, 0.3, Color(0.92, 0.97, 1.0), "wall_plaster_blue")
	# rows of chunky CRT stations
	for row in range(3):
		for col in [-6.2, -2.1, 2.1, 6.2]:
			c.prop("computer_station", col, -4.9 + row * 3.4, 0.0)
	c.prop("computer_station", 0.0, 5.6, 180.0)
	# back wall: whiteboard + server cabinets
	c.b("paper").add_box(Vector3(0, 2.4, -7.2), Vector3(7.6, 1.6, 0.08), Color(0.96, 0.97, 0.94), 1.0)
	c.b("wood").add_box(Vector3(0, 2.4, -7.24), Vector3(7.9, 1.85, 0.06), Color(0.8, 0.62, 0.4), 1.0)
	c.b("paper").add_box(Vector3(-3.8, 2.9, -7.14), Vector3(0.6, 0.2, 0.04), Color(0.2, 0.5, 0.85), 1.0)
	c.prop("locker_bank", -8.6, -6.95, 0.0)
	c.block(-8.6, -6.95, 1.25, 0.5, 0.0, 0.0, 2.0)
	c.prop("locker_bank", 8.6, -6.95, 0.0)
	c.block(8.6, -6.95, 1.25, 0.5, 0.0, 0.0, 2.0)
	c.prop("filing_cabinet", -9.6, -5.5, -90.0)
	c.block(-9.6, -5.5, 0.65, 0.6, 0.0, 0.0, 1.4)
	# side walls: posters, clock, blinds-like windows
	c.window_x(-9.84, -2.2, 2.5, 2.4, 1.4, 1)
	c.window_x(-9.84, 2.2, 2.5, 2.4, 1.4, 1)
	for i in range(4):
		c.b("paper").add_box(Vector3(-9.76, 2.1 - i * 0.32 + 0.4, 4.6), Vector3(0.05, 0.16, 1.6), Color(0.3, 0.42, 0.55), 1.0)
	c.prop("clock", 0.0, 7.3, 180.0, 3.5)
	c.prop("trash_can", -9.0, 6.7, 0.0)
	c.prop("planter", 9.1, 6.5, 0.0, 0.0, 0.9)
	c.block(9.1, 6.5, 0.95, 0.95, 0.0, 0.0, 0.9)
	c.prop("bookshelf", -8.8, 5.2, -90.0)
	for p in [Vector2(-5.5, -4.8), Vector2(5.5, -4.8), Vector2(-5.5, -1.4), Vector2(5.5, -1.4), Vector2(-5.5, 2.0), Vector2(5.5, 2.0), Vector2(0, 4.6)]:
		c.light_panel(p.x, p.y, H, 2.0, 0.55)



	# ---- COMPUTER LAB EXPANSION: esports arena + server hall (29x22 -> 58x32 m post-scale)
	var blue_wall := Color(0.92, 0.97, 1.0)
	_east_wing(c, 10.0, -7.5, 7.5, 30.0, -10.0, 12.0, 4.8, "floor_carpet", Color(0.82, 0.9, 1.0), 0.5, blue_wall, "wall_plaster_blue")
	c.wall(10.0, -7.5, 10.0, 7.5, H, 4.8, 0.3, blue_wall, "wall_plaster_blue")
	c.b("floor_tile_blue").add_floor(13.0, 28.0, -8.0, -0.5, 0.026, Color(0.78, 0.88, 0.96), 0.5)
	for wx in [-6.0, 0.0, 6.0]:
		c.window_x(29.7, wx, 2.8, 3.0, 1.6, -1)
	for pz in [-7.5, 1.0, 8.0]:
		c.light_panel(13.5, pz, 4.8, 2.3, 0.6)
		c.light_panel(19.5, pz, 4.8, 2.3, 0.6)
		c.light_panel(25.5, pz, 4.8, 2.3, 0.6)
	# esports rows: two banks of tables facing a big projection wall
	for row2 in range(2):
		for col2 in [14.5, 18.0, 21.5, 25.0]:
			c.prop("computer_station", col2, 2.2 + row2 * 3.4, 180.0)
	# giant screen on the east wall
	c.b("paper").add_box(Vector3(29.7, 3.0, 4.0), Vector3(0.08, 2.4, 6.4), Color(0.12, 0.2, 0.34), 1.0)
	c.b("window_pane", GLOW).add_box(Vector3(29.62, 3.0, 4.0), Vector3(0.04, 2.0, 5.8), Color(0.55, 0.85, 1.0), 1.0)
	# server racks / cabinets along the north wall
	for sx in [12.5, 14.6, 16.7, 18.8, 20.9, 23.0]:
		c.prop("filing_cabinet", sx, -9.4, 0.0)
		c.block(sx, -9.4, 0.7, 0.65, 0.0, 0.0, 1.4)
		c.b("window_pane", GLOW).add_box(Vector3(sx, 1.55, -9.36), Vector3(0.32, 0.12, 0.05), Color(0.35, 1.0, 0.6), 1.0)
	# lockers + benches along the south wall
	for lx in [12.8, 14.1, 15.4, 25.6, 26.9, 28.2]:
		c.prop("locker_bank", lx, 11.4, 180.0)
		c.block(lx, 11.4, 1.25, 0.5, 0.0, 0.0, 2.0)
	c.prop("bench", 20.5, 10.8, 0.0)
	c.prop("trash_can", 22.0, 10.8, 0.0)
	c.prop("planter", 24.5, -8.8, 0.0, 0.0, 0.9)
	c.block(24.5, -8.8, 0.95, 0.95, 0.0, 0.0, 0.9)
	c.prop("bulletin_board", 11.2, -2.0, 90.0, 2.2)


static func _science_lab(c: Ctx) -> void:
	var H: float = 4.2
	c.ceiling_h = H
	c.params["ambient_color"] = Color(0.46, 0.5, 0.56)
	c.params["sun_color"] = Color(0.95, 0.95, 0.82)
	c.player_spawn = Vector3(0, 0, 6.5)
	c.ally_spawns = [Vector3(-1.8, 0, 6.9), Vector3(1.8, 0, 6.9), Vector3(-2.6, 0, 7.4), Vector3(2.6, 0, 7.4)]
	c.bounds = Rect2(-11, -10, 42, 22)
	c.spawn_points = [Vector3(14.5, 0, -4.2), Vector3(20.5, 0, -4.2), Vector3(26.5, 0, -4.2), Vector3(14.5, 0, -1.0),
		Vector3(20.5, 0, 0.0), Vector3(26.5, 0, 1.0), Vector3(14.5, 0, 9.2), Vector3(20.5, 0, 9.2), Vector3(26.5, 0, 9.2), Vector3(-8.6, 0, -6.0), Vector3(8.6, 0, -6.0), Vector3(0, 0, -6.0), Vector3(-8.6, 0, -2.6), Vector3(8.6, 0, -2.6),
		Vector3(0, 0, -2.6), Vector3(-8.6, 0, 1.2), Vector3(8.6, 0, 1.2), Vector3(0, 0, 1.2), Vector3(-4.2, 0, 4.2), Vector3(4.2, 0, 4.2)]
	c.b("floor_tile_blue").add_floor(-11, 11, -8, 8, 0, Color(0.96, 1.0, 0.98), 0.5)
	c.ceiling(-11, 11, -8, 8, H)
	c.wall(-11.15, -8, 11.15, -8, 0, H, 0.3, WHITE)
	c.wall(-11.15, 8, 11.15, 8, 0, H, 0.3, WHITE)
	c.wall(-11.15, -8, -11.15, 8, 0, H, 0.3, WHITE)
	# lower tiled band
	c.b("wall_tile").add_box(Vector3(-10.82, 0.85, 0), Vector3(0.08, 1.7, 15.8), Color(0.95, 1.0, 0.97), 0.6)
	c.b("wall_tile").add_box(Vector3(0, 0.85, -7.82), Vector3(21.6, 1.7, 0.08), Color(0.95, 1.0, 0.97), 0.6)
	# lab benches: 2 rows of 3 long benches + demo desk
	for z in [-3.0, 0.6]:
		for x in [-5.8, 0.0, 5.8]:
			c.prop("cafeteria_table", x, z, 0.0, 0.0, 0.9)
	c.prop("teacher_desk", 0.0, -6.5, 180.0)
	c.prop("teacher_desk", -3.4, -6.6, 180.0)
	c.prop("teacher_desk", 3.4, -6.6, 180.0)
	# chalkboard, sink counter, cabinets
	c.prop("chalkboard", 0.0, -7.72, 180.0, 2.3)
	c.prop("clock", 0.0, -7.76, 180.0, 3.55)
	c.prop("bookshelf", -9.6, -7.1, 0.0)
	c.prop("bookshelf", 9.6, -7.1, 0.0)
	c.block(-9.6, -7.1, 1.45, 0.5, 0.0, 0.0, 2.0)
	c.block(9.6, -7.1, 1.45, 0.5, 0.0, 0.0, 2.0)
	c.b("metal").add_box(Vector3(8.4, 0.48, 6.9), Vector3(0.75, 0.96, 1.8), Color(0.8, 0.86, 0.92), 0.8)
	c.block(9.7, 6.8, 0.7, 1.8, 0.0, 0.0, 1.1)
	# periodic table poster on right wall (grid of coloured tiles)
	var pc := [Color(0.86, 0.36, 0.3), Color(0.3, 0.56, 0.86), Color(0.94, 0.78, 0.3), Color(0.42, 0.76, 0.44), Color(0.65, 0.42, 0.84)]
	c.b("paper").add_box(Vector3(30.82, 2.55, -0.6), Vector3(0.06, 1.5, 3.6), Color(0.14, 0.15, 0.2), 1.0)
	for r in range(4):
		for col in range(8):
			if (r == 0 and col > 1) or (r == 1 and col in [0, 1]) or (r == 2 and col < 6) or (r == 3 and col in [0, 1, 2]):
				c.b("paper").add_box(Vector3(30.76, 3.02 - r * 0.32, -2.0 + col * 0.4), Vector3(0.04, 0.26, 0.33), pc[(r * 3 + col) % pc.size()], 1.0)
	c.window_x(-10.84, -4.2, 2.6, 2.6, 1.5, 1)
	c.window_x(-10.84, 1.4, 2.6, 2.6, 1.5, 1)
	c.window_z(7.84, -6.6, 2.6, 2.4, 1.4, -1)
	c.window_z(7.84, 6.6, 2.6, 2.4, 1.4, -1)
	c.prop("trash_can", -10.2, 7.2, 0.0)
	c.prop("planter", 10.0, 7.2, 0.0, 0.0, 0.9)
	c.block(10.0, 7.2, 0.95, 0.95, 0.0, 0.0, 0.9)
	c.prop("bulletin_board", -10.84, 5.2, -90.0, 2.2)
	for p in [Vector2(-6.0, -4.8), Vector2(6.0, -4.8), Vector2(-6.0, 0.4), Vector2(6.0, 0.4), Vector2(-6.0, 4.6), Vector2(6.0, 4.6)]:
		c.light_panel(p.x, p.y, H, 2.1, 0.55)



	# ---- SCIENCE LAB EXPANSION: greenhouse + chem annex (33x24 -> 63x33 m post-scale)
	_east_wing(c, 11.0, -8.0, 8.0, 31.0, -10.0, 12.0, 4.8, "floor_tile_blue", Color(0.94, 1.0, 0.97), 0.5, WHITE)
	c.wall(11.0, -8.0, 11.0, 8.0, H, 4.8, 0.3, WHITE)
	var glass_col := Color(0.6, 0.9, 0.85)
	for gz in [-7.0, 0.0, 7.0]:
		c.window_x(30.7, gz, 2.7, 4.0, 2.0, -1)
	c.b("window_pane", GLOW).add_box(Vector3(30.78, 4.0, 0.0), Vector3(0.05, 2.0, 20.0), Color(0.5, 0.8, 0.72), 1.0)
	for pz2 in [-7.0, 1.0, 8.0]:
		c.light_panel(14.5, pz2, 4.8, 2.3, 0.6)
		c.light_panel(20.5, pz2, 4.8, 2.3, 0.6)
		c.light_panel(26.5, pz2, 4.8, 2.3, 0.6)
	# raised planting beds (low cover) with soil + green crops
	for bx3 in [14.0, 18.5, 23.0, 27.5]:
		c.b("wood").add_box(Vector3(bx3, 0.25, -7.6), Vector3(3.4, 0.5, 2.2), Color(0.46, 0.34, 0.22), 0.6)
		c.block(bx3, -7.6, 3.4, 2.2, 0.0, 0.0, 0.5)
		c.b("fabric").add_box(Vector3(bx3, 0.55, -7.6), Vector3(3.0, 0.18, 1.8), Color(0.22, 0.52, 0.24), 0.8)
		c.b("fabric").add_box(Vector3(bx3 - 0.6, 0.8, -7.6), Vector3(0.6, 0.4, 0.6), Color(0.32, 0.68, 0.3), 0.8)
		c.b("paper").add_box(Vector3(bx3 + 0.5, 0.78, -7.3), Vector3(0.35, 0.3, 0.35), Color(0.9, 0.5, 0.3), 0.9)
	# chem benches in the middle
	for tz2 in [1.5, 6.5]:
		for tx3 in [14.0, 20.0, 26.0]:
			c.prop("cafeteria_table", tx3, tz2, 0.0, 0.0, 1.1)
	# fume hood + glass cabinets + sink on the south wall
	c.b("metal").add_box(Vector3(14.0, 0.9, 11.0), Vector3(3.2, 1.8, 0.9), Color(0.74, 0.8, 0.86), 0.8)
	c.block(14.0, 11.0, 3.2, 0.9, 0.0, 0.0, 1.8)
	for cx2 in [20.0, 22.5, 25.0]:
		c.prop("bookshelf", cx2, 11.35, 180.0, 0.0, 1.05)
		c.block(cx2, 11.35, 1.45, 0.5, 0.0, 0.0, 2.0)
	c.prop("trash_can", 28.0, 11.2, 0.0)
	c.prop("planter", 12.2, 10.8, 0.0, 0.0, 0.9)
	c.block(12.2, 10.8, 0.95, 0.95, 0.0, 0.0, 0.9)
	c.prop("clock", 20.0, 11.35, 180.0, 3.6)


static func _admin(c: Ctx) -> void:
	var H: float = 4.2
	c.ceiling_h = H
	c.params["ambient_color"] = Color(0.48, 0.44, 0.44)
	c.params["sun_color"] = Color(1.0, 0.88, 0.66)
	c.params["fog_color"] = Color(0.64, 0.62, 0.68)
	c.player_spawn = Vector3(0, 0, 6.2)
	c.ally_spawns = [Vector3(-1.8, 0, 6.6), Vector3(1.8, 0, 6.6), Vector3(-2.6, 0, 7.2), Vector3(2.6, 0, 7.2)]
	c.bounds = Rect2(-10, -10, 40, 22)
	c.spawn_points = [Vector3(14.0, 0, -7.5), Vector3(20.0, 0, -7.8), Vector3(26.0, 0, -7.0), Vector3(14.5, 0, -1.0),
		Vector3(20.0, 0, 0.0), Vector3(26.0, 0, 1.0), Vector3(14.5, 0, 8.0), Vector3(20.0, 0, 8.6), Vector3(26.0, 0, 8.0), Vector3(-7.2, 0, -6.2), Vector3(7.2, 0, -6.2), Vector3(0, 0, -6.6), Vector3(-8.0, 0, -2.6), Vector3(8.0, 0, -2.6),
		Vector3(0, 0, -4.7), Vector3(-8.0, 0, 2.2), Vector3(8.0, 0, 2.2), Vector3(-4.0, 0, 3.2), Vector3(4.0, 0, 3.2),
		Vector3(0, 0, -0.4), Vector3(-3.4, 0, -0.8), Vector3(3.4, 0, -0.8)]
	c.b("floor_carpet").add_floor(-10, 10, -8, 8, 0, Color(0.9, 0.86, 0.88), 0.5)
	c.ceiling(-10, 10, -8, 8, H)
	c.wall(-10.15, -8, 10.15, -8, 0, H, 0.3, Color(1.0, 0.95, 0.86))
	c.wall(-10.15, 8, 10.15, 8, 0, H, 0.3, Color(1.0, 0.95, 0.86))
	c.wall(-10.15, -8, -10.15, 8, 0, H, 0.3, Color(1.0, 0.95, 0.86))
	c.wall(10.15, -8, 10.15, 8, 0, H, 0.3, Color(1.0, 0.95, 0.86))
	c.wainscot_x(-9.84, -7.8, 7.8, 1, Color(0.52, 0.36, 0.28), 1.25)
	c.wainscot_x(9.84, -7.8, 7.8, -1, Color(0.52, 0.36, 0.28), 1.25)
	c.wainscot_z(-7.84, -9.8, 9.8, 1, Color(0.52, 0.36, 0.28), 1.25)
	c.wainscot_z(7.84, -9.8, 9.8, -1, Color(0.52, 0.36, 0.28), 1.25)
	# reception counter (U shape opening toward the player)
	var wood := Color(0.56, 0.34, 0.2)
	var top := Color(0.72, 0.5, 0.3)
	c.b("wood").add_box(Vector3(0, 0.56, -2.7), Vector3(9.6, 1.12, 0.72), wood, 0.7)
	c.b("wood").add_box(Vector3(0, 1.14, -2.7), Vector3(9.9, 0.08, 0.9), top, 0.8)
	# (reception counter is low cover the AI can step over — no collision so nobody gets boxed into the U)
	c.b("wood").add_box(Vector3(-4.5, 0.56, -4.2), Vector3(0.72, 1.12, 3.0), wood, 0.7)
	c.b("wood").add_box(Vector3(-4.5, 1.14, -4.2), Vector3(0.9, 0.08, 3.2), top, 0.8)
	c.b("wood").add_box(Vector3(4.5, 0.56, -4.2), Vector3(0.72, 1.12, 3.0), wood, 0.7)
	c.b("wood").add_box(Vector3(4.5, 1.14, -4.2), Vector3(0.9, 0.08, 3.2), top, 0.8)
	# secretary desks & waiting area
	c.prop("computer_station", -1.6, -3.5, 180.0)
	c.prop("computer_station", 1.8, -3.5, 180.0)
	c.prop("bench", -7.2, 1.8, 0.0)
	c.prop("bench", -7.2, 3.6, 0.0)
	c.prop("bench", 7.2, 1.8, 0.0)
	c.prop("bench", 7.2, 3.6, 0.0)
	c.prop("planter", -8.8, 6.9, 0.0, 0.0, 0.95)
	c.block(-8.8, 6.9, 1.0, 1.0, 0.0, 0.0, 0.9)
	c.prop("planter", 8.8, 6.9, 0.0, 0.0, 0.95)
	c.block(8.8, 6.9, 1.0, 1.0, 0.0, 0.0, 0.9)
	c.prop("trash_can", 9.0, 0.3, 0.0)
	# back wall: filing cabinets, portraits, flag, clock
	for x in [-8.6, -7.8, -7.0, 7.0, 7.8, 8.6]:
		c.prop("filing_cabinet", x, -7.6, 0.0)
	c.block(-7.8, -7.6, 2.5, 0.7, 0.0, 0.0, 1.4)
	c.block(7.8, -7.6, 2.5, 0.7, 0.0, 0.0, 1.4)
	c.prop("flag", -9.2, -6.4, 0.0, 0.0, 0.95)
	c.prop("flag", 9.2, -6.4, 0.0, 0.0, 0.95)
	# big official portrait (built from boxes) + nameplate
	c.b("wood").add_box(Vector3(0, 3.0, -7.78), Vector3(2.5, 1.9, 0.12), Color(0.78, 0.58, 0.26), 0.8)
	c.b("paper").add_box(Vector3(0, 3.0, -7.7), Vector3(2.1, 1.5, 0.06), Color(0.22, 0.32, 0.5), 1.0)
	c.b("fabric").add_box(Vector3(0, 2.62, -7.64), Vector3(0.95, 0.65, 0.06), Color(0.38, 0.14, 0.2), 1.0)
	c.b("fabric").add_box(Vector3(0, 3.18, -7.64), Vector3(0.46, 0.5, 0.06), Color(0.92, 0.72, 0.54), 1.0)
	c.b("paper").add_box(Vector3(0, 3.43, -7.63), Vector3(0.5, 0.16, 0.05), Color(0.82, 0.82, 0.86), 1.0)
	c.b("paper").add_box(Vector3(0, 2.56, -7.78), Vector3(2.5, 0.34, 0.08), Color(0.86, 0.68, 0.3), 1.0)
	c.prop("clock", 5.8, -7.8, 0.0, 3.3)
	# windows & bulletin board
	c.window_z(7.84, -6.4, 2.5, 2.6, 1.45, -1)
	c.window_z(7.84, 6.2, 2.5, 2.6, 1.45, -1)
	c.window_x(-9.84, -4.6, 2.55, 2.4, 1.45, 1)
	c.window_x(-9.84, 5.0, 2.55, 2.4, 1.45, 1)
	for p in [Vector2(-5.5, -5.5), Vector2(5.5, -5.5), Vector2(-5.5, -1.5), Vector2(5.5, -1.5), Vector2(-5.5, 3.5), Vector2(5.5, 3.5), Vector2(0, 5.2)]:
		c.light_panel(p.x, p.y, H, 2.1, 0.55)



	# ---- ADMIN EXPANSION: records hall + detention wing (29x23 -> 58x32 m post-scale)
	var cream := Color(1.0, 0.95, 0.86)
	_east_wing(c, 10.0, -8.0, 8.0, 30.0, -10.0, 12.0, 4.8, "floor_carpet", Color(0.9, 0.86, 0.88), 0.5, cream)
	c.wall(10.0, -8.0, 10.0, 8.0, H, 4.8, 0.3, cream)
	c.wainscot_x(29.6, -9.5, 11.5, -1, Color(0.52, 0.36, 0.28), 1.25)
	c.b("floor_wood").add_floor(12.0, 28.0, -7.5, 9.5, 0.026, Color(0.78, 0.64, 0.48), 0.45)
	for wz3 in [-7.0, 0.0, 7.0]:
		c.window_x(29.7, wz3, 2.6, 3.0, 1.6, -1)
	for pz3 in [-7.0, 1.0, 8.0]:
		c.light_panel(14.0, pz3, 4.8, 2.3, 0.6)
		c.light_panel(20.0, pz3, 4.8, 2.3, 0.6)
		c.light_panel(26.0, pz3, 4.8, 2.3, 0.6)
	# records stacks: rows of tall filing cabinets and shelving
	for rx in [13.0, 16.0, 19.0, 22.0, 25.0, 27.5]:
		c.prop("filing_cabinet", rx, -9.0, 0.0)
		c.block(rx, -9.0, 0.68, 0.62, 0.0, 0.0, 1.4)
		c.prop("bookshelf", rx, 10.6, 180.0, 0.0, 1.1)
		c.block(rx, 10.6, 1.4, 0.5, 0.0, 0.0, 2.0)
	# long records tables + benches
	for tx4 in [15.5, 22.0]:
		c.prop("cafeteria_table", tx4, 1.0, 90.0, 0.0, 1.3)
		c.prop("cafeteria_table", tx4, 6.0, 90.0, 0.0, 1.3)
	# detention rows: benches facing a spotlighted podium
	for bxx in [14.5, 17.5, 20.5]:
		c.prop("bench", bxx, -4.4, 0.0)
		c.prop("bench", bxx, -2.6, 180.0)
	c.b("wood").add_box(Vector3(25.0, 0.5, -3.5), Vector3(2.2, 1.0, 1.8), Color(0.56, 0.36, 0.22), 0.7)
	c.block(25.0, -3.5, 2.2, 1.8, 0.0, 0.0, 1.0)
	c.prop("flag", 25.0, -5.0, 0.0, 1.0)
	c.prop("planter", 12.2, 9.4, 0.0, 0.0, 0.95)
	c.block(12.2, 9.4, 1.0, 1.0, 0.0, 0.0, 0.9)
	c.prop("planter", 28.0, 9.6, 0.0, 0.0, 0.95)
	c.block(28.0, 9.6, 1.0, 1.0, 0.0, 0.0, 0.9)
	c.prop("clock", 20.0, -9.8, 0.0, 3.6)
	c.prop("trash_can", 27.0, 8.4, 0.0)
	# formal portraits on the wing's inner wall
	for px2 in [-3.0, 0.0, 3.0]:
		c.b("wood").add_box(Vector3(11.7, 2.6, px2), Vector3(0.12, 1.5, 1.9), Color(0.78, 0.58, 0.26), 0.8)
		c.b("paper").add_box(Vector3(11.62, 2.6, px2), Vector3(0.06, 1.15, 1.5), Color(0.2, 0.3, 0.48), 1.0)


static func _auditorium(c: Ctx) -> void:
	var H: float = 6.0
	c.ceiling_h = H
	c.params["ambient_color"] = Color(0.4, 0.35, 0.44)
	c.params["sun_color"] = Color(1.0, 0.84, 0.6)
	c.params["fog_color"] = Color(0.34, 0.26, 0.32)
	c.params["fog_start"] = 16.0
	c.params["fog_end"] = 46.0
	c.player_spawn = Vector3(0, 0, 9.4)
	c.ally_spawns = [Vector3(-1.8, 0, 9.8), Vector3(1.8, 0, 9.8), Vector3(-2.6, 0, 10.3), Vector3(2.6, 0, 10.3)]
	c.bounds = Rect2(-12, -11, 24, 22)
	c.spawn_points = [Vector3(-7.5, 0, -3.6), Vector3(7.5, 0, -3.6), Vector3(-7.5, 0, 0.4), Vector3(7.5, 0, 0.4),
		Vector3(-7.5, 0, 4.0), Vector3(7.5, 0, 4.0), Vector3(-4.2, 0, 2.2), Vector3(4.2, 0, 2.2),
		Vector3(0, 0, 1.2), Vector3(0, 0, 5.2), Vector3(-4.4, 0, 6.6), Vector3(4.4, 0, 6.6), Vector3(0, 0, -5.6)]
	c.b("floor_carpet").add_floor(-12, 12, -11, 11, 0, Color(0.95, 0.82, 0.82), 0.45)
	c.ceiling(-12, 12, -11, 11, H)
	c.wall(-12.15, -11, 12.15, -11, 0, H, 0.3, Color(0.86, 0.76, 0.72))
	c.wall(-12.15, 11, 12.15, 11, 0, H, 0.3, Color(0.86, 0.76, 0.72))
	c.wall(-12.15, -11, -12.15, 11, 0, H, 0.3, Color(0.86, 0.76, 0.72))
	c.wall(12.15, -11, 12.15, 11, 0, H, 0.3, Color(0.86, 0.76, 0.72))
	# gold trim panels high on walls
	for i in range(6):
		c.b("fabric").add_box(Vector3(-10.0 + i * 4.0, 4.6, 10.82), Vector3(1.8, 1.7, 0.08), Color(0.6, 0.2, 0.24), 0.7)
		c.b("fabric").add_box(Vector3(-11.82, 4.6, -8.5 + i * 3.4), Vector3(0.08, 1.7, 1.6), Color(0.6, 0.2, 0.24), 0.7)
		c.b("fabric").add_box(Vector3(11.82, 4.6, -8.5 + i * 3.4), Vector3(0.08, 1.7, 1.6), Color(0.6, 0.2, 0.24), 0.7)
	# stage: raised platform x -9..9, z -10.4..-6.2
	c.b("floor_wood").add_box(Vector3(0, 0.42, -8.3), Vector3(18.0, 0.84, 4.2), Color(0.9, 0.74, 0.5), 0.6)
	c.block(0, -8.3, 18.0, 4.2, 0.0, 0.0, 0.9)
	c.b("wood").add_box(Vector3(0, 0.3, -6.08), Vector3(18.2, 0.16, 0.2), Color(0.86, 0.66, 0.26), 0.8)
	# stage steps
	c.b("wood").add_box(Vector3(0, 0.14, -5.45), Vector3(4.2, 0.28, 0.75), Color(0.84, 0.64, 0.3), 0.8)
	c.b("wood").add_box(Vector3(0, 0.42, -5.95), Vector3(4.2, 0.28, 0.6), Color(0.8, 0.6, 0.28), 0.8)
	# curtains at the back and sides of the stage
	for i in range(7):
		c.prop("stage_curtain", -9.2 + i * 3.0, -10.25, 0.0, 2.5, 2.0)
	c.prop("stage_curtain", -10.3, -8.2, 0.0, 2.5, 2.2)
	c.prop("stage_curtain", 10.3, -8.2, 0.0, 2.5, 2.2)
	c.b("wood").add_box(Vector3(0, 5.6, -10.55), Vector3(22.8, 0.28, 0.35), Color(0.86, 0.66, 0.26), 0.8)
	# banner over the stage
	c.b("fabric").add_box(Vector3(0, 5.0, -10.15), Vector3(10.5, 1.3, 0.12), Color(0.66, 0.12, 0.18), 0.8)
	c.b("paper").add_box(Vector3(0, 5.05, -10.06), Vector3(6.2, 0.42, 0.05), Color(0.96, 0.82, 0.4), 1.0)
	c.b("paper").add_box(Vector3(0, 4.66, -10.06), Vector3(3.6, 0.22, 0.05), Color(0.95, 0.9, 0.8), 1.0)
	# podium on stage, slightly off-centre
	c.prop("podium", 0.0, -7.8, 180.0, 0.84, 1.05)
	# audience benches: four rows, two blocks each side with a clear centre aisle
	for z in [-2.2, 0.9, 4.0, 7.1]:
		for x in [-7.4, -5.0, 5.0, 7.4]:
			c.prop("bench", x, z, 0.0, 0.0, 0.95)
	# aisle strips + wall sconces (emissive)
	c.b("fabric").add_box(Vector3(0, 0.004, 2.5), Vector3(2.4, 0.008, 16.4), Color(0.74, 0.16, 0.2), 0.7)
	for i in range(5):
		c.b("window_pane", GLOW).add_box(Vector3(-11.78, 3.2, -6.5 + i * 3.4), Vector3(0.08, 0.45, 0.45), Color(1.0, 0.82, 0.46), 1.0)
		c.b("window_pane", GLOW).add_box(Vector3(11.78, 3.2, -6.5 + i * 3.4), Vector3(0.08, 0.45, 0.45), Color(1.0, 0.82, 0.46), 1.0)
	# side emergency doors + curtains at the back
	c.prop("door", -11.84, 8.4, 90.0, 0.02)
	c.prop("door", 11.84, 8.4, -90.0, 0.02)
	c.prop("stage_curtain", -10.4, 10.7, 0.0, 0.0, 2.2)
	c.prop("stage_curtain", 10.4, 10.7, 0.0, 0.0, 2.2)
	c.prop("planter", -10.9, 9.3, 0.0, 0.0, 0.95)
	c.block(-10.9, 9.3, 1.0, 1.0, 0.0, 0.0, 0.9)
	c.prop("planter", 10.9, 9.3, 0.0, 0.0, 0.95)
	c.block(10.9, 9.3, 1.0, 1.0, 0.0, 0.0, 0.9)
	# ceiling lights: stage warm spots + house dim panels
	for x in [-6.0, -2.0, 2.0, 6.0]:
		c.light_panel(x, -5.2, H, 2.2, 0.55)
	for p in [Vector2(-5.5, 0.0), Vector2(5.5, 0.0), Vector2(-5.5, 6.0), Vector2(5.5, 6.0), Vector2(0, 9.0)]:
		c.light_panel(p.x, p.y, H, 2.0, 0.5)
