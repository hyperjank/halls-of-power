extends Node3D
## Regression: visual ground overlays must stay under the 6.5 cm ground-FX plane after layout scaling.

func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var checks := [["playground", "floor_asphalt", 0.055], ["playground", "floor_grass", 0.03],
		["schoolyard", "floor_asphalt", 0.055], ["gym", "floor_wood", 0.04],
		["library", "floor_wood", 0.04], ["cafeteria", "floor_linoleum", 0.06]]
	var all_ok := true
	for ch in checks:
		var lid: String = str(ch[0])
		var bucket: String = str(ch[1])
		var limit: float = float(ch[2])
		var holder := Node3D.new()
		add_child(holder)
		var info: Dictionary = ArenaBuilder.build(holder, lid)
		var root: Node3D = info["root"]
		var mi: MeshInstance3D = root.get_node_or_null("Geo_" + bucket)
		var top := -1.0
		if mi != null and mi.mesh != null:
			var ab: AABB = mi.mesh.get_aabb()
			top = (ab.position.y + ab.size.y) * root.scale.y
		print("GROUND %s/%s top=%.4f m  limit=%.3f  fx_line=0.065  ok=%s" % [lid, bucket, top, limit, str(top >= 0.0 and top <= limit)])
		if top < 0.0 or top > limit:
			all_ok = false
		holder.queue_free()
		await get_tree().process_frame
	print("GROUND_DONE all_ok=", all_ok)
	get_tree().quit()
