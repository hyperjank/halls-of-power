extends Node3D
## Headed autoplay test: plays a territory with the player autopilot and captures screenshots.

var battle: BattleController
var elapsed := 0.0
var next_shot := 7.0
var shot_n := 0
var t_id := "rm101"
var time_scale := 1.0
var finished := false
var max_seconds := 240.0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--territory="):
			t_id = a.split("=")[1]
		if a.begins_with("--speed="):
			time_scale = float(a.split("=")[1])
	Engine.time_scale = time_scale
	Game.new_game()
	battle = BattleController.new()
	battle.name = "Battle"
	add_child(battle)
	battle.battle_won.connect(_on_won)
	battle.battle_lost.connect(_on_lost)
	battle.start(t_id, true)
	print("BATTLE_TEST_START ", t_id, " scale=", time_scale)


func _process(delta: float) -> void:
	if finished:
		return
	elapsed += delta / maxf(time_scale, 0.01)
	if battle == null:
		return
	if elapsed >= next_shot and next_shot < 40.0:
		next_shot += 8.0
		shot_n += 1
		_snap("_battle_%s_%02d.png" % [t_id, shot_n])
	if int(elapsed) % 10 == 0 and int(elapsed) != int(elapsed - delta):
		print("STATUS t=%.1f %s" % [elapsed, str(battle.get_quick_status())])
	if elapsed > max_seconds and not finished:
		finished = true
		print("BATTLE_TEST_TIMEOUT ", str(battle.get_quick_status()))
		get_tree().quit()


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://screenshots/" + name))
	print("SHOT ", name)


func _on_won(summary: Dictionary) -> void:
	finished = true
	Engine.time_scale = 1.0
	print("BATTLE_WON ", JSON.stringify({"name": summary.get("name"), "kills": summary.get("kills"), "time": summary.get("time"), "level": summary.get("level"), "first": summary.get("first_clear"), "reward": summary.get("reward_item", {}).get("name", ""), "reward_rarity": summary.get("reward_item", {}).get("rarity", ""), "bonus": summary.get("bonus_text", "")}))
	# victory screenshot after HUD settles for 1 frame (battle scene still visible)
	await get_tree().process_frame
	await get_tree().process_frame
	await _snap("_battle_%s_won.png" % t_id)
	get_tree().quit()


func _on_lost(summary: Dictionary) -> void:
	finished = true
	Engine.time_scale = 1.0
	print("BATTLE_LOST ", JSON.stringify(summary), " status=", str(battle.get_quick_status()))
	await _snap("_battle_%s_lost.png" % t_id)
	get_tree().quit()
