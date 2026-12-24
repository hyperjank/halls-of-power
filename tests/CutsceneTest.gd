extends "res://scripts/Main.gd"

func _ready() -> void:
	super._ready()
	call_deferred("_run")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _run() -> void:
	var scr := CutsceneScreen.new()
	add_child(scr)
	scr.setup("boss_food_truck_baron")
	await _wait(0.2)
	print("CUTSCENE scene=", scr.scene_id, " pages=", scr.pages.size(), " speaker=", scr.speaker_lbl.text, " text_len=", scr.text_lbl.text.length(), " hint=", scr.hint_lbl.text)
	scr.advance()
	await _wait(0.3)
	print("CUTSCENE closed=", not is_instance_valid(scr) or scr.is_queued_for_deletion())
	var scr2 := CutsceneScreen.new()
	add_child(scr2)
	scr2.setup("chapter_5")
	await _wait(0.2)
	var ks: Dictionary = CutsceneScreen.scene_keys()
	var missing: Array = []
	for sid in ks.keys():
		for pg in ks[sid]:
			var v: String = str(pg.get("voice", ""))
			if v != "" and not Audio.has_voice(v):
				missing.append(v)
	print("CUTSCENE missing_voices=", missing)
	get_tree().quit()
