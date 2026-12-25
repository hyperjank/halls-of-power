extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://screenshots/%s.png" % name))

func _run() -> void:
	await _wait(0.6)
	for pair in [["boss_hilda", "cutscene_portrait_hilda"], ["chapter_2", "cutscene_portrait_milo"]]:
		var scr := CutsceneScreen.new()
		ui_layer.add_child(scr)
		scr.setup(str(pair[0]))
		await _wait(0.8)
		var p: CutscenePortrait = scr.portrait
		var mname: String = str(p.model.model_name) if p != null and p.model != null and is_instance_valid(p.model) else "none"
		print("PORTRAIT scene=", pair[0], " portrait=", p != null, " model=", mname, " speaker=", scr.speaker_lbl.text, " pages=", scr.pages.size())
		await _shot(str(pair[1]))
		# advance through a page (single-page scenes close themselves)
		scr.advance()
		await _wait(0.3)
		if pair[0] == "chapter_2" and is_instance_valid(scr):
			await _wait(0.6)
			var p2: CutscenePortrait = scr.portrait
			print("PORTRAIT_ADV speaker=", scr.speaker_lbl.text, " model=", p2.model.model_name if p2 != null and p2.model != null else "none")
			await _shot("cutscene_portrait_milo_page2")
		if is_instance_valid(scr):
			scr.queue_free()
		await _wait(0.2)
	# check all leader/companion speakers resolve to a real character model
	var names: Array = ["Principal Powers", "Milo", "Priscilla", "Dex", "Tank", "Sunny", "Wren", "The Bookworm", "Admin Admin", "Lunch Lady Hilda"]
	for mid in ["hall_enforcer", "sub_driver", "recess_warden", "lunch_sub", "club_treasurer", "detention_proctor", "faculty_sentinel", "night_guard", "rival_arcade", "hoa_inspector"]:
		names.append(str(GameData.leaders.get(mid, {}).get("name", mid)))
	var bad: int = 0
	for nm in names:
		var mod: String = CutscenePortrait.model_for(str(nm))
		var kit: Dictionary = Assets.get_kit(mod)
		if mod == "" or kit.is_empty():
			bad += 1
			print("PORTRAIT_MISSING ", nm, " -> ", mod)
	print("PORTRAIT_DONE all_resolved=", bad == 0, " checked=", names.size())
	get_tree().quit()
