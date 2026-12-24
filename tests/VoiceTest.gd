extends Node

func _ready() -> void:
	print("VOICE_TEST start")
	var crew: Array = GameData.companions if "companions" in GameData else []
	# verify every companion wave line has a matching clip, and indices cycle
	var missing: Array = []
	var ids: Array = ["milo", "priscilla", "dex", "tank", "sunny", "wren"]
	var seen_voice: Dictionary = {}
	for cid in ids:
		var c: Dictionary = GameData.companion(cid)
		var lines: Array = c.get("lines", {}).get("wave", [])
		for i in range(lines.size()):
			var vid: String = cid + "_wave" if i == 0 else "%s_wave_%d" % [cid, i + 1]
			if not Audio.has_voice(vid):
				missing.append(vid)
			seen_voice[vid] = true
	for i in range(6):
		Game.crew_moment_line("milo", "wave")
		var idx: int = Game.crew_last_index("milo", "wave")
		var vid2: String = "milo_wave" if idx == 0 else "milo_wave_%d" % (idx + 1)
		print("VOICE_CYCLE ", i, " idx=", idx, " clip=", vid2, " exists=", Audio.has_voice(vid2))
	for extra in ["principal_announce_1", "principal_announce_4", "milo_call_1", "milo_call_4", "boss_principal_powers_2", "boss_hoa_president_2"]:
		if not Audio.has_voice(extra):
			missing.append(extra)
	print("VOICE_TEST total_clips=", Audio.voice_streams.size(), " wave_clips=", seen_voice.size(), " missing=", missing)
	get_tree().quit()
