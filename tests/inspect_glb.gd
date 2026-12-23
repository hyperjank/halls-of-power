extends SceneTree

func _init():
	var ps := load("res://assets/models/chars/player.glb") as PackedScene
	var n := ps.instantiate()
	print("ROOT ", n.name, " type ", n.get_class())
	_dump(n, 0)
	var mi := _find_mesh(n)
	if mi:
		var m: ArrayMesh = mi.mesh
		print("mesh surfaces=", m.get_surface_count(), " material=", m.surface_get_material(0))
		var arr := m.surface_get_arrays(0)
		print("arrays=", arr.size(), " has_color=", arr[Mesh.ARRAY_COLOR] != null, " has_uv=", arr[Mesh.ARRAY_TEX_UV] != null, " verts=", arr[Mesh.ARRAY_VERTEX].size() if arr[Mesh.ARRAY_VERTEX] != null else -1)
		if arr[Mesh.ARRAY_COLOR] != null:
			print("first colors=", arr[Mesh.ARRAY_COLOR].slice(0, 4))
		if arr[Mesh.ARRAY_TEX_UV] != null:
			print("first uv=", arr[Mesh.ARRAY_TEX_UV].slice(0, 4))
	n.free()
	quit()

func _dump(n: Node, d: int):
	print("  ".repeat(d), n.name, " [", n.get_class(), "]")
	for c in n.get_children():
		_dump(c, d + 1)

func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r := _find_mesh(c)
		if r:
			return r
	return null
