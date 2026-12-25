class_name PauseMenu
extends Control
## In-battle pause overlay. The tree is paused while this is open (process_mode ALWAYS).

signal resume_requested
signal inventory_requested
signal abandon_requested
signal title_requested

var _panel: PanelContainer
var _first_btn: Button


func _ready() -> void:
	UIKit.full_rect(self)
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.8)
	UIKit.full_rect(dim)
	add_child(dim)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UIKit.panel_style(UIKit.GOLD, UIKit.PANEL, 1, 14))
	_panel.position = Vector2(200, 62)
	_panel.size = Vector2(240, 236)
	add_child(_panel)
	var v := UIKit.vbox(6)
	_panel.add_child(v)
	v.add_child(UIKit.label("BATTLE PAUSED", 8, UIKit.GOLD, "pixel_bold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label("TAKE A BREATH", 22, UIKit.INK, "ui_bold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label("The bell is not going anywhere.", 9, UIKit.MUTED, "ui", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.hsep(UIKit.GOLD_SOFT, 1))
	var b1 := UIKit.button("RESUME  [ESC]", UIKit.GOLD, true, Vector2(210, 30), 13)
	_first_btn = b1
	b1.pressed.connect(func(): resume_requested.emit())
	v.add_child(b1)
	var b2 := UIKit.button("GEAR & ATTRIBUTES  [TAB]", UIKit.TEAL, false, Vector2(210, 26), 11)
	b2.pressed.connect(func(): inventory_requested.emit())
	v.add_child(b2)
	var b3 := UIKit.button("ABANDON BATTLE → MAP", UIKit.GOLD_SOFT, false, Vector2(210, 26), 11)
	b3.pressed.connect(func(): abandon_requested.emit())
	v.add_child(b3)
	var b4 := UIKit.button("SAVE & TITLE SCREEN", UIKit.MUTED, false, Vector2(210, 24), 10)
	b4.pressed.connect(func(): title_requested.emit())
	v.add_child(b4)
	visible = false


func open() -> void:
	visible = true
	if _first_btn != null and is_instance_valid(_first_btn):
		_first_btn.call_deferred("grab_focus")


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		resume_requested.emit()


func close() -> void:
	visible = false
