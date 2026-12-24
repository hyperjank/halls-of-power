extends Node
## Audio - pooled SFX playback + crossfading looping music. All audio is procedurally
## generated WAV (see tools/gen_audio.py) and loaded at runtime.

const SFX_NAMES := [
	"swing_light", "swing_heavy", "hit_light", "hit_heavy", "crit", "hurt", "dash", "special", "pickup", "coin",
	"heal", "levelup", "enemy_down", "leader_down", "victory", "defeat", "ui_click", "ui_hover", "ui_confirm",
	"ui_back", "throw", "bounce", "roar", "slam", "capture", "crowd", "whoosh"
]
const MUSIC_NAMES := ["campaign", "battle", "boss", "afterschool", "ngplus", "boss_after"]
const VOICE_IDS := ["principal_1", "principal_2", "principal_3", "milo_wave", "priscilla_wave", "dex_wave", "tank_wave", "sunny_wave", "wren_wave", "marge_wave", "boss_officer_marge", "boss_lunch_lady_hilda", "boss_the_bookworm", "boss_admin_admin", "boss_captain_chad", "boss_coach_brenda", "boss_principal_powers"]
const POOL_SIZE := 14

var sfx_streams: Dictionary = {}
var music_streams: Dictionary = {}
var voice_streams: Dictionary = {}
var voice_player: AudioStreamPlayer
var pool: Array = []
var _next: int = 0
var music_a: AudioStreamPlayer
var music_b: AudioStreamPlayer
var _active_music: AudioStreamPlayer
var current_music: String = ""
var sfx_volume_db: float = -4.5
var music_volume_db: float = -11.0
var rng := RandomNumberGenerator.new()


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) == -1:
		AudioServer.add_bus()
		var idx: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	for bn in ["Music", "SFX", "Voice"]:
		_ensure_bus(bn)
	for n in SFX_NAMES:
		var p := "res://assets/audio/sfx_%s.wav" % n
		if ResourceLoader.exists(p):
			sfx_streams[n] = load(p)
	for n in MUSIC_NAMES:
		var p := "res://assets/audio/music_%s.wav" % n
		if ResourceLoader.exists(p):
			var s: AudioStream = load(p)
			if s is AudioStreamWAV:
				var w := s as AudioStreamWAV
				w.loop_mode = AudioStreamWAV.LOOP_FORWARD
				w.loop_begin = 0
				w.loop_end = int(round(w.get_length() * w.mix_rate))
			music_streams[n] = s
	for i in POOL_SIZE:
		var pl := AudioStreamPlayer.new()
		pl.bus = "SFX"
		pl.volume_db = sfx_volume_db
		add_child(pl)
		pool.append(pl)
	music_a = AudioStreamPlayer.new()
	music_b = AudioStreamPlayer.new()
	for m in [music_a, music_b]:
		m.bus = "Music"
		m.volume_db = -60.0
		add_child(m)
	_active_music = null
	voice_player = AudioStreamPlayer.new()
	voice_player.bus = "Voice"
	voice_player.volume_db = -1.0
	add_child(voice_player)
	for vid in VOICE_IDS:
		var vp: String = "res://assets/audio/voice/%s.wav" % vid
		if ResourceLoader.exists(vp):
			voice_streams[vid] = load(vp)
	var vdir := DirAccess.open("res://assets/audio/voice")
	if vdir != null:
		for fn in vdir.get_files():
			if fn.ends_with(".wav"):
				var extra: String = fn.get_basename()
				if not voice_streams.has(extra):
					var ep: String = "res://assets/audio/voice/" + fn
					if ResourceLoader.exists(ep):
						voice_streams[extra] = load(ep)


func sfx(name: String, pitch: float = 1.0, volume_db: float = 0.0, pitch_random: float = 0.06) -> void:
	if not sfx_streams.has(name):
		return
	var pl: AudioStreamPlayer = pool[_next]
	_next = (_next + 1) % POOL_SIZE
	pl.stream = sfx_streams[name]
	pl.pitch_scale = clampf(pitch + rng.randf_range(-pitch_random, pitch_random), 0.3, 2.5)
	pl.volume_db = sfx_volume_db + volume_db
	pl.play()


func play_music(name: String, fade: float = 0.6, restart: bool = false) -> void:
	if not music_streams.has(name):
		return
	if current_music == name and not restart and _active_music != null and _active_music.playing:
		return
	current_music = name
	var incoming: AudioStreamPlayer = music_b if _active_music == music_a else music_a
	var outgoing: AudioStreamPlayer = _active_music
	if incoming.stream != music_streams[name]:
		incoming.stream = music_streams[name]
	incoming.volume_db = -40.0
	incoming.play()
	_active_music = incoming
	var tw := create_tween().set_parallel(true)
	tw.tween_property(incoming, "volume_db", music_volume_db, fade)
	if outgoing != null and outgoing != incoming and outgoing.playing:
		tw.tween_property(outgoing, "volume_db", -50.0, fade)
		tw.chain().tween_callback(func():
			if outgoing != _active_music:
				outgoing.stop()
		)


func stop_music(fade: float = 0.5) -> void:
	current_music = ""
	for m in [music_a, music_b]:
		if m.playing:
			var tw := create_tween()
			tw.tween_property(m, "volume_db", -50.0, fade)
			tw.tween_callback(m.stop)
	_active_music = null


func play_ui_click() -> void:
	sfx("ui_click", 1.0, -4.0, 0.02)


func play_ui_hover() -> void:
	sfx("ui_hover", 1.0, -10.0, 0.02)


func has_voice(id: String) -> bool:
	return voice_streams.has(id)


func voice(id: String, pitch: float = 1.0, volume_db: float = 0.0) -> bool:
	if not voice_streams.has(id):
		return false
	if voice_player == null:
		return false
	voice_player.stream = voice_streams[id]
	voice_player.pitch_scale = pitch
	voice_player.volume_db = volume_db
	voice_player.play()
	return true
