extends Node
## Assets - loads textures, GLB kits and shader materials, and hands out PS1-styled
## materials/scenes with shared caches.  This is the runtime half of the asset pipeline
## (tools/blender_build_assets.py + tools/gen_textures.py produce the files it loads).

const PSX_SHADER_PATH := "res://assets/shaders/psx_surface.gdshader"
const TEX_NAMES := ["fabric", "paper", "floor_linoleum", "floor_wood", "floor_tile_blue", "floor_gym", "floor_carpet",
	"floor_grass", "floor_asphalt", "wall_plaster", "wall_plaster_blue", "wall_brick", "wall_tile", "metal", "ceiling",
	"wood", "window_pane", "sky", "fx_spark", "fx_glow", "fx_ring", "fx_slash", "fx_blob"]
const FONT_FILES := {
	"pixel": "res://assets/fonts/Silkscreen-Regular.ttf",
	"pixel_bold": "res://assets/fonts/Silkscreen-Bold.ttf",
	"ui": "res://assets/fonts/ChakraPetch-Medium.ttf",
	"ui_semibold": "res://assets/fonts/ChakraPetch-SemiBold.ttf",
	"ui_bold": "res://assets/fonts/ChakraPetch-Bold.ttf"
}

var shader: Shader
var textures: Dictionary = {}
var fonts: Dictionary = {}
var _mat_cache: Dictionary = {}
var _kit_cache: Dictionary = {}
var _prop_cache: Dictionary = {}
var _weapon_cache: Dictionary = {}
var _listener_ready := false

# default look shared by all surface materials
const DEFAULTS := {
	"sun_dir": Vector3(0.42, 0.8, 0.44),
	"sun_color": Color(1.0, 0.92, 0.76),
	"ambient_color": Color(0.42, 0.46, 0.56),
	"fog_color": Color(0.70, 0.84, 0.92),
	"fog_start": 20.0,
	"fog_end": 64.0,
	"affine": 0.0,
	"snap_grid": 180.0,
	"quantize_levels": 28.0,
	"dither_strength": 0.85
}


func _ready() -> void:
	shader = load(PSX_SHADER_PATH)
	for n in TEX_NAMES:
		var p := "res://assets/textures/%s.png" % n
		if ResourceLoader.exists(p):
			textures[n] = load(p)
		else:
			push_warning("Missing texture: " + p)
	for k in FONT_FILES.keys():
		if ResourceLoader.exists(FONT_FILES[k]):
			fonts[k] = load(FONT_FILES[k])
	# warm common materials
	for n in ["fabric", "floor_linoleum", "wall_plaster", "wood", "floor_wood", "floor_grass", "floor_asphalt", "metal"]:
		surface_mat(n)


func tex(name: String) -> Texture2D:
	return textures.get(name, null)


func font(kind: String) -> Font:
	return fonts.get(kind, fonts.get("ui", null))


## Returns a cached ShaderMaterial for a texture name with optional uniform overrides.
## params may contain: sun_dir, sun_color, ambient_color, fog_color, fog_start, fog_end,
## affine, snap_grid, tex_mix, emission, quantize_levels, dither_strength, flash, tint.
func surface_mat(tex_name: String, params: Dictionary = {}) -> ShaderMaterial:
	var key := tex_name + "|"
	var merged := DEFAULTS.duplicate()
	# keep cache keys deterministic
	var pkeys := params.keys()
	pkeys.sort()
	for k in pkeys:
		merged[k] = params[k]
		key += str(k) + "=" + str(params[k]) + ";"
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = shader
	if textures.has(tex_name):
		m.set_shader_parameter("albedo_tex", textures[tex_name])
	m.set_shader_parameter("tex_mix", 1.0)
	if tex_name == "fabric":
		m.set_shader_parameter("tex_mix", 0.65)
	for k in merged.keys():
		m.set_shader_parameter(k, merged[k])
	_mat_cache[key] = m
	return m


func get_kit(model: String) -> Dictionary:
	if _kit_cache.has(model):
		return _kit_cache[model]
	var path := "res://assets/models/chars/%s.glb" % model
	if not ResourceLoader.exists(path):
		push_warning("Missing character kit: " + path + " (falling back to player)")
		if model != "player":
			return get_kit("player")
		return {}
	var ps := load(path) as PackedScene
	if ps == null:
		return {}
	var inst := ps.instantiate()
	var parts: Dictionary = {}
	_collect_meshes(inst, parts)
	inst.free()
	_kit_cache[model] = parts
	return parts


func _collect_meshes(node: Node, parts: Dictionary) -> void:
	if node is MeshInstance3D:
		parts[String(node.name).to_lower()] = (node as MeshInstance3D).mesh
	for c in node.get_children():
		_collect_meshes(c, parts)


func make_mesh_instance(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 0.2
	return mi


func spawn_prop(key: String, params: Dictionary = {}) -> Node3D:
	var path := "res://assets/models/props/%s.glb" % key
	if not ResourceLoader.exists(path):
		push_warning("Missing prop: " + path)
		return Node3D.new()
	if not _prop_cache.has(path):
		_prop_cache[path] = load(path)
	var ps := _prop_cache[path] as PackedScene
	if ps == null:
		return Node3D.new()
	var inst := ps.instantiate()
	var mat := surface_mat("fabric", params)
	_override_materials(inst, mat)
	return inst


func spawn_weapon(key: String, params: Dictionary = {}) -> Node3D:
	var path := "res://assets/models/weapons/%s.glb" % key
	if not ResourceLoader.exists(path):
		push_warning("Missing weapon model: %s (falling back to meterstick; run tools/validate_content.py)" % path)
		path = "res://assets/models/weapons/meterstick.glb"
	if not ResourceLoader.exists(path):
		return Node3D.new()
	if not _weapon_cache.has(path):
		_weapon_cache[path] = load(path)
	var ps := _weapon_cache[path] as PackedScene
	if ps == null:
		return Node3D.new()
	var inst := ps.instantiate()
	var mat := surface_mat("fabric", params)
	_override_materials(inst, mat)
	return inst


func _override_materials(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_override_materials(c, mat)


## Billboard sprite material for FX particles / damage popups (alpha blended, unshaded, nearest).
func fx_material(tex_name: String, additive: bool = true, billboard: bool = true) -> StandardMaterial3D:
	var key := "fx_%s_%s_%s" % [tex_name, additive, billboard]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex(tex_name)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
	_mat_cache[key] = m
	return m
