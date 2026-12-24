extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _snap(shot: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/%s.png" % shot))
	print("RAG_SHOT ", shot)

func _run() -> void:
	Game.new_game()
	_enter_campaign(false, "rm101")
	await _wait(0.4)
	start_battle("rm101", true)
	await _wait(3.2)
	var es = get_tree().get_nodes_in_group("enemies")
	print("RAG enemies=", es.size())
	if es.size() > 0:
		var e = es[0]
		# put the enemy in front of the player so it is on camera
		var p = battle.player
		e.global_position = p.global_position + Vector3(0, 0, -2.2)
		await _wait(0.2)
		p.autoplay = false
		await _wait(0.3)
		e.global_position = p.global_position + p.forward() * 2.6
		await _wait(0.1)
		e.on_death(p.global_position, {})
		var rr = Ragdoll._active[0] if Ragdoll._active.size() > 0 else null
		print("RAG spawned active=", Ragdoll._active.size(), " pieces=", rr.get_child_count() if rr != null else 0)
		await _wait(0.18)
		if rr != null:
			for ch in rr.get_children():
				if ch is RigidBody3D:
					print("RAGP ", ch.position, " vis=", ch.visible, " g=", ch.global_position)
		await _snap("ragdoll_test")
		await _wait(0.8)
		await _snap("ragdoll_test2")
	get_tree().quit()
