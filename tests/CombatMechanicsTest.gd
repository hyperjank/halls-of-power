extends Node3D
## Regression for v1.3 combat character: poise thresholds, attack tokens, Prefect guard,
## boss enrage, and bouncing dodgeballs.

var battle: BattleController


func _ready() -> void:
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _run() -> void:
	Game.new_game()
	battle = BattleController.new()
	battle.name = "Battle"
	add_child(battle)
	battle.start("rm101", false)
	await _wait(0.45)
	var pl = battle.player

	# ---- attack tokens: max 2 melee windups at once
	var dummies: Array = []
	for i in range(4):
		var n := Node3D.new()
		add_child(n)
		dummies.append(n)
	var t0: bool = battle.request_attack_token(dummies[0])
	var t1: bool = battle.request_attack_token(dummies[1])
	var t2: bool = battle.request_attack_token(dummies[2])
	var t2_blocked: bool = battle.request_attack_token(dummies[3])
	battle.release_attack_token(dummies[0])
	var t3: bool = battle.request_attack_token(dummies[3])
	print("COMBAT tokens first3=", [t0, t1, t2], " fourth_blocked=", (not t2_blocked), " fourth_after_release=", t3)
	for n in dummies:
		n.queue_free()

	# ---- Prefect guard: frontal light hit is reduced and not staggered; heavy guard-breaks
	var pref: Enemy = battle._spawn_enemy(GameData.archetype_scaled("prefect", 5), Vector3(0, 0.02, -5.0), 0.0)
	pref.rotation.y = PI  # face +Z toward the player
	pref.target = pl
	var ppos: Vector3 = pl.global_position
	var hp0: float = pref.hp
	pref.take_damage(100.0, Vector3(pref.global_position.x, 0.02, pref.global_position.z + 2.0), 0.0, {"stun": 0.06, "guard_break": 0.0})
	var blocked_dmg: float = hp0 - pref.hp
	var not_staggered: bool = pref.state != "approach" or pref.stun_t <= 0.05
	var hp1: float = pref.hp
	pref.take_damage(100.0, Vector3(pref.global_position.x, 0.02, pref.global_position.z + 2.0), 0.0, {"stun": 0.45, "guard_break": 0.4})
	var heavy_dmg: float = hp1 - pref.hp
	print("COMBAT guard blocked_dmg=%.1f (expect ~22) blocked_no_stun=%s heavy_dmg=%.1f guard_broken_t=%.2f ok=%s" % [blocked_dmg, str(not_staggered), heavy_dmg, pref.guard_broken_t, str(heavy_dmg > 90.0 and blocked_dmg < 30.0 and not_staggered and pref.guard_broken_t > 1.0)])

	# ---- guard chip: sustained frontal pressure (3 blocked hits) breaks a Prefect's guard
	pref.guard_broken_t = 0.0
	pref.guard_chip = 0.0
	pref.stun_t = 0.0
	var fpos: Vector3 = Vector3(pref.global_position.x, 0.02, pref.global_position.z + 2.0)
	var chip_open_after := -1
	for i in range(1, 4):
		pref.take_damage(20.0, fpos, 0.0, {"stun": 0.06, "guard_break": 0.0})
		if pref.guard_broken_t > 0.0:
			chip_open_after = i
			break
	print("COMBAT guard_chip opened_after_hits=", chip_open_after, " (expect 3) ok=", chip_open_after == 3)

	# ---- poise thresholds: normal monitor ignores light stun, heavy interrupts; leader ignores special, heavy interrupts
	var mon: Enemy = battle._spawn_enemy(GameData.archetype_scaled("hall_monitor", 5), Vector3(3, 0.02, -5.0), 0.0)
	mon.target = pl
	mon.state = "windup"; mon.state_t = 0.0; mon.state_dur = 2.0; mon.stun_t = 0.06
	await get_tree().physics_frame
	await get_tree().physics_frame
	var light_kept_windup: bool = mon.state == "windup"
	mon.state = "windup"; mon.state_t = 0.0; mon.state_dur = 2.0; mon.stun_t = 0.45
	await get_tree().physics_frame
	await get_tree().physics_frame
	var heavy_interrupted: bool = mon.state == "approach"
	print("COMBAT poise_monitor light_stun_keeps_windup=", light_kept_windup, " heavy_interrupts=", heavy_interrupted)
	var lead: Enemy = battle._spawn_enemy(GameData.leader_scaled("deputy_kevin", 4), Vector3(-3, 0.02, -5.0), 0.0)
	lead.target = pl
	lead.state = "windup"; lead.state_t = 0.0; lead.state_dur = 2.0; lead.stun_t = 0.30
	await get_tree().physics_frame
	await get_tree().physics_frame
	var special_kept_windup: bool = lead.state == "windup"
	lead.state = "windup"; lead.state_t = 0.0; lead.state_dur = 2.0; lead.stun_t = 0.45
	await get_tree().physics_frame
	await get_tree().physics_frame
	var leader_heavy_interrupts: bool = lead.state == "approach"
	print("COMBAT poise_leader special_keeps_windup=", special_kept_windup, " heavy_interrupts=", leader_heavy_interrupts)

	# ---- boss enrage at 32% hp
	var spd0: float = lead.speed
	var cds0: float = lead.ability_cd
	lead.hp = lead.max_hp * 0.24
	lead.take_damage(lead.max_hp * 0.025, pl.global_position, 0.0, {"stun": 0.0})
	print("COMBAT enrage enraged=", lead.enraged, " speed=", snappedf(spd0, 0.01), "->", snappedf(lead.speed, 0.01), " ability_cd=", snappedf(cds0, 0.01), "->", snappedf(lead.ability_cd, 0.01), " ok=", lead.enraged and lead.speed > spd0 and lead.ability_cd < cds0)

	# ---- bouncing dodgeball reflects off a wall once
	var proj := DodgeballProjectile.new()
	battle.add_child(proj)
	proj.setup(battle, Vector3(0.0, 1.4, 6.0), Vector3(30.0, 1.4, 6.0), 22.0, 2.0, 2.5, "enemy", 1)
	await _wait(0.7)
	var bounced: bool = is_instance_valid(proj) and proj.bounces_left == 0
	print("COMBAT bounce alive_with_bounces_used=", bounced, " life=", (snappedf(proj.life, 0.01) if is_instance_valid(proj) else -1.0))
	if is_instance_valid(proj):
		proj.queue_free()

	# ---- weapon status effects: bleed ticks, slow reduces move speed, vuln increases damage
	var sx_pos := Vector3(3.5, 0.02, -6.0)
	var b1: Enemy = battle._spawn_enemy(GameData.archetype_scaled("bully", 5), sx_pos, 0.0)
	b1.target = pl
	var bh0: float = b1.hp
	b1.apply_status("bleed", 2.0, 40.0)
	await _wait(0.65)
	var bleed_ok: bool = b1.hp < bh0 - 10.0
	b1.apply_status("slow", 2.0, 0.30)
	var slow_ok: bool = b1.move_speed() < b1.speed * 0.75
	var plain: Enemy = battle._spawn_enemy(GameData.archetype_scaled("bully", 5), Vector3(-3.5, 0.02, -6.0), 0.0)
	var ev: Enemy = battle._spawn_enemy(GameData.archetype_scaled("bully", 5), Vector3(0.0, 0.02, -7.5), 0.0)
	ev.apply_status("vuln", 4.0, 0.20)
	var d_plain: float = plain.take_damage(60.0, plain.global_position + Vector3(1, 0, 0), 0.0, {"stun": 0.0, "guard_break": 0.0})
	var d_vuln: float = ev.take_damage(60.0, ev.global_position + Vector3(1, 0, 0), 0.0, {"stun": 0.0, "guard_break": 0.0})
	print("COMBAT statuses bleed_ticked=", bleed_ok, " slow_ratio=", snappedf(b1.move_speed() / b1.speed, 0.01), " vuln_ratio=", snappedf(d_vuln / maxf(0.01, d_plain), 0.01), " trait=", str(pl.stats.get("weapon_trait", "")))
	b1.queue_free(); plain.queue_free(); ev.queue_free()

	# screenshot of the new HUD warning marker during a windup
	mon.state = "windup"; mon.state_t = 0.0; mon.state_dur = 2.0; mon.stun_t = 0.0
	pref.state = "approach"; pref.stun_t = 0.0; pref.guard_broken_t = 0.0
	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/combat_windup_markers.png"))
	print("COMBAT_DONE")
	get_tree().quit()
