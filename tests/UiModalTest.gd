extends "res://scripts/Main.gd"
## Regression test: the opening story cutscene pages must close on both paths.

func _ready() -> void:
	super._ready()
	call_deferred("_run")


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _find_btn(text: String) -> Button:
	for b in strategy_screen.find_children("*", "Button", true, false):
		if str(b.text).begins_with(text):
			return b
	return null


func _run() -> void:
	Game.new_game()
	_enter_campaign(true, "")
	await _wait(0.7)
	print("MODAL page0 open=", strategy_screen.modal_layer != null, " next=", _find_btn("NEXT") != null)
	var n := _find_btn("NEXT")
	if n != null:
		n.pressed.emit()
	await _wait(0.3)
	var n2 := _find_btn("NEXT")
	print("MODAL page1 modal=", strategy_screen.modal_layer != null, " next=", n2 != null)
	if n2 != null:
		n2.pressed.emit()
	await _wait(0.3)
	var go := _find_btn("STEP INTO ROOM 1A")
	print("MODAL page2 modal=", strategy_screen.modal_layer != null, " go=", go != null)
	if go != null:
		go.pressed.emit()
	await _wait(0.8)
	print("MODAL after_go screen=", screen, " overlay=", current_overlay, " battle=", battle != null, " state=", battle.state if battle != null else "-", " strat_visible=", strategy_screen.visible, " modal=", strategy_screen.modal_layer != null)
	if battle != null:
		_cleanup_battle()
	# back-to-map path on a fresh campaign
	Game.set_flag("intro_seen", false)
	_enter_campaign(true, "")
	await _wait(0.7)
	var a := _find_btn("NEXT")
	if a != null:
		a.pressed.emit()
	await _wait(0.25)
	var b := _find_btn("NEXT")
	if b != null:
		b.pressed.emit()
	await _wait(0.25)
	var back := _find_btn("NOT YET")
	print("MODAL back=", back != null)
	if back != null:
		back.pressed.emit()
	await _wait(0.6)
	print("MODAL after_back screen=", screen, " strat_visible=", strategy_screen.visible, " modal=", strategy_screen.modal_layer != null, " overlay=", current_overlay, " strat_modal_child=", strategy_screen.get_node_or_null("modal_layer") != null)
	get_tree().quit()
