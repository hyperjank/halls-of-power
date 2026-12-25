class_name EndingScreen
extends Control
## Campaign ending card shown the first time the Auditorium falls. Ties the whole
## progression loop together with a report card of the player's conquest.

signal keep_playing_requested
signal title_requested

var f_px: Font
var f_pxb: Font
var f_ui: Font
var f_uib: Font
var _t: float = 0.0


func _ready() -> void:
	UIKit.full_rect(self)
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	f_px = Assets.font("pixel")
	f_pxb = Assets.font("pixel_bold")
	f_ui = Assets.font("ui")
	f_uib = Assets.font("ui_bold")
	_build()


## Rebuild the card so its report card and loadout reflect the state at the moment
## the ending is shown (the node is created at app start, long before any campaign ends).
func refresh() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_build()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.025, 0.035, 0.075, 0.94)
	UIKit.full_rect(dim)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.panel_style(UIKit.GOLD, UIKit.PANEL, 1, 14))
	panel.position = Vector2(42, 16)
	panel.size = Vector2(556, 328)
	add_child(panel)
	var v := UIKit.vbox(5)
	panel.add_child(v)
	v.add_child(UIKit.label("PRINCIPAL POWERS DEFEATED  //  THE FINAL BELL", 8, UIKit.GOLD, "pixel_bold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label("THE SCHOOL IS YOURS", 30, UIKit.INK, "ui_bold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label("Twelve territories. One microphone. Zero permission slips.", 10, UIKit.TEAL, "ui_semibold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))
	v.add_child(UIKit.label_wrapped("It started with a meterstick and a homeroom nobody respected. Then came the East Hallway, the lunch line, the gym, the library, the lab, the yard and the front office. Now the seats in the Auditorium are full, and every single one of them is facing you.", 11, Color(0.9, 0.92, 0.98), "ui", 520))
	v.add_child(UIKit.label_wrapped("You are no longer the new kid. You are the reason the bell waits for permission. The Principal's crown is in your backpack, wedged between a spork and a very rare pair of sneakers. There is talk of a student council. There is talk of a statue. There is talk, mostly, of you.", 11, Color(0.9, 0.92, 0.98), "ui", 520))
	v.add_child(UIKit.hsep(Color(0.3, 0.36, 0.52, 0.6), 1))
	# report card stats
	var stats: Dictionary = Game.state.get("stats", {})
	var grid := UIKit.hbox(10)
	v.add_child(grid)
	var cells := [
		["FINAL LEVEL", str(Game.level())],
		["TERRITORIES", "%d / %d" % [Game.owned_count(), Game.total_territories()]],
		["KILLS", str(int(stats.get("kills", 0)))],
		["LOOT FOUND", str(int(stats.get("loot_found", 0)))],
		["TIME PLAYED", UIKit.format_time(float(Game.state.get("playtime", 0.0)))],
		["BATTLES WON", str(int(stats.get("victories", 0)))],
	]
	for c in cells:
		var cell := PanelContainer.new()
		cell.add_theme_stylebox_override("panel", UIKit.sb(Color(0.06, 0.09, 0.15, 0.95), Color(0.3, 0.38, 0.55, 0.7), 1, 4))
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv := UIKit.vbox(0)
		cell.add_child(cv)
		cv.add_child(UIKit.label(str(c[0]), 6, UIKit.MUTED, "pixel_bold", HORIZONTAL_ALIGNMENT_CENTER))
		cv.add_child(UIKit.label(str(c[1]), 14, UIKit.GOLD, "ui_bold", HORIZONTAL_ALIGNMENT_CENTER))
		grid.add_child(cell)
	var w: Dictionary = Game.get_equipped("weapon")
	var loadout := UIKit.label("GEAR:  %s  •  %s  •  %s  •  %s" % [str(w.get("name", "?")), str(Game.get_equipped("outfit").get("name", "?")), str(Game.get_equipped("shoes").get("name", "?")), str(Game.get_equipped("charm").get("name", "?"))], 7, UIKit.MUTED, "ui_semibold", HORIZONTAL_ALIGNMENT_CENTER)
	loadout.clip_text = true
	v.add_child(loadout)
	v.add_child(UIKit.spacer(2))
	var row := UIKit.hbox(8)
	v.add_child(row)
	var keep := UIKit.button("KEEP CONQUERING PINECREST", UIKit.GOLD, true, Vector2(240, 30), 13)
	keep.call_deferred("grab_focus")
	keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keep.pressed.connect(func(): keep_playing_requested.emit())
	row.add_child(keep)
	var tb := UIKit.button("TITLE SCREEN", UIKit.TEAL, false, Vector2(150, 30), 11)
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.pressed.connect(func(): title_requested.emit())
	row.add_child(tb)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	# celebratory gold confetti behind the panel
	for i in range(46):
		var seed_x: float = fmod(float(i * 97 + 13), 640.0)
		var speed: float = 18.0 + fmod(float(i * 31), 34.0)
		var y: float = fmod(float(i * 53 + 17) + _t * speed, 380.0) - 10.0
		var x: float = seed_x + sin(_t * (0.7 + (i % 5) * 0.13) + i) * 14.0
		var col: Color = [Color(1.0, 0.82, 0.3), Color(0.25, 0.88, 0.82), Color(1.0, 0.5, 0.32), Color(0.96, 0.96, 0.9)][i % 4]
		col.a = 0.55
		draw_rect(Rect2(x, y, 5.0 + (i % 3) * 2.0, 2.5), col)
