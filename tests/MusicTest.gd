extends Node

func _ready() -> void:
	var ok: Array = []
	var missing: Array = []
	for n in ["campaign", "battle", "boss", "afterschool", "ngplus", "boss_after"]:
		if Audio.music_streams.has(n):
			var s: AudioStream = Audio.music_streams[n]
			ok.append("%s:%.1fs" % [n, s.get_length()])
		else:
			missing.append(n)
	Audio.play_music("afterschool", 0.1, true)
	print("MUSIC_TEST tracks=", ok, " missing=", missing, " active=", Audio.current_music)
	Audio.play_music("boss_after", 0.1, true)
	print("MUSIC_TEST boss_active=", Audio.current_music)
	# after-school battle picks afterschool; ng+ picks ngplus
	Audio.play_music("ngplus", 0.1, true)
	print("MUSIC_TEST ngplus_active=", Audio.current_music)
	get_tree().quit()
