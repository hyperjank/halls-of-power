class_name UIKit
extends RefCounted
## Shared visual language for menus, campaign map, inventory and result screens.
## Colours and styleboxes mirror the in-battle HUD (deep navy panels, warm gold trim,
## school-sports condensed type, tiny pixel labels).

const BG := Color(0.045, 0.065, 0.12, 1.0)
const BG2 := Color(0.07, 0.10, 0.18, 1.0)
const PANEL := Color(0.075, 0.105, 0.185, 0.97)
const PANEL_LIGHT := Color(0.11, 0.15, 0.25, 0.97)
const PANEL_DEEP := Color(0.04, 0.055, 0.10, 0.95)
const GOLD := Color(1.0, 0.82, 0.25, 1.0)
const GOLD_SOFT := Color(0.95, 0.78, 0.45, 1.0)
const ORANGE := Color(1.0, 0.55, 0.2, 1.0)
const TEAL := Color(0.25, 0.88, 0.82, 1.0)
const BLUE := Color(0.33, 0.62, 1.0, 1.0)
const RED := Color(1.0, 0.36, 0.34, 1.0)
const GREEN := Color(0.45, 0.88, 0.5, 1.0)
const PURPLE := Color(0.72, 0.5, 1.0, 1.0)
const INK := Color(0.94, 0.95, 0.98, 1.0)
const MUTED := Color(0.62, 0.69, 0.84, 1.0)
const DIM := Color(0.42, 0.48, 0.62, 1.0)
const DARK_TEXT := Color(0.07, 0.07, 0.1, 1.0)


static func sb(bg: Color, border: Color = Color(0, 0, 0, 0), bw: int = 1, pad: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(0)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	return s


static func panel_style(border: Color = GOLD, bg: Color = PANEL, bw: int = 1, pad: int = 8) -> StyleBoxFlat:
	var s := sb(bg, border, bw, pad)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 4
	s.shadow_offset = Vector2(2, 3)
	return s


static func label(text: String, size: int = 11, color: Color = INK, font_kind: String = "ui_semibold", align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	apply_label(l, size, color, font_kind)
	return l


static func apply_label(l: Label, size: int, color: Color = INK, font_kind: String = "ui_semibold") -> void:
	l.add_theme_font_override("font", Assets.font(font_kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.06, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func label_wrapped(text: String, size: int = 9, color: Color = MUTED, font_kind: String = "ui", min_width: float = 100.0) -> Label:
	var l := label(text, size, color, font_kind)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = min_width
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return l


static func button(text: String, accent: Color = GOLD, filled: bool = false, min_size: Vector2 = Vector2(0, 24), font_size: int = 11) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = min_size
	b.add_theme_font_override("font", Assets.font("ui_bold"))
	b.add_theme_font_size_override("font_size", font_size)
	if filled:
		b.add_theme_stylebox_override("normal", sb(accent, accent.lightened(0.3), 1, 4))
		b.add_theme_stylebox_override("hover", sb(accent.lightened(0.22), Color(1, 1, 1, 0.9), 1, 4))
		b.add_theme_stylebox_override("pressed", sb(accent.darkened(0.2), accent, 1, 4))
		b.add_theme_color_override("font_color", DARK_TEXT)
		b.add_theme_color_override("font_hover_color", DARK_TEXT)
		b.add_theme_color_override("font_pressed_color", DARK_TEXT)
	else:
		b.add_theme_stylebox_override("normal", sb(Color(0.10, 0.14, 0.24, 0.95), Color(accent.r, accent.g, accent.b, 0.7), 1, 4))
		b.add_theme_stylebox_override("hover", sb(Color(accent.r * 0.32, accent.g * 0.32, accent.b * 0.32, 0.98), accent, 1, 4))
		b.add_theme_stylebox_override("pressed", sb(Color(accent.r * 0.45, accent.g * 0.45, accent.b * 0.45, 1.0), accent.lightened(0.3), 1, 4))
		b.add_theme_color_override("font_color", accent.lightened(0.25))
		b.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
		b.add_theme_color_override("font_pressed_color", Color(1, 1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.42, 0.47, 0.58, 1.0))
	b.add_theme_stylebox_override("disabled", sb(Color(0.07, 0.09, 0.14, 0.9), Color(0.22, 0.26, 0.36, 0.9), 1, 4))
	b.add_theme_stylebox_override("focus", sb(Color(0.18, 0.22, 0.32, 0.98), Color(1.0, 0.92, 0.55, 1.0), 2, 4))
	b.mouse_entered.connect(func(): if not b.disabled: Audio.play_ui_hover())
	b.pressed.connect(func(): Audio.play_ui_click())
	return b


static func hsep(color: Color = Color(0.3, 0.36, 0.5, 0.5), h: float = 1.0) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func spacer(h: float = 4.0, w: float = 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func hbox(sep: int = 4) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func vbox(sep: int = 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func full_rect(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0


static func format_time(sec: float) -> String:
	var s := int(round(sec))
	return "%d:%02d" % [s / 60, s % 60]


static func rarity_name(item: Dictionary) -> String:
	return str(GameData.rarity(str(item.get("rarity", "common"))).get("name", "Common")).to_upper()


static func item_title(item: Dictionary) -> String:
	return str(item.get("name", "Unknown Item"))


static func item_subtitle(item: Dictionary) -> String:
	return "LV %d  %s  //  %s" % [int(item.get("level", 1)), GameData.slot_name(str(item.get("slot", ""))), rarity_name(item)]


## Rich text (BBCode) block for item stats lines; used by popups and the inventory.
static func item_stats_bb(item: Dictionary, compare_with: Dictionary = {}) -> String:
	if item.is_empty():
		return "[color=#8a95ad]Nothing equipped.[/color]"
	var lines: Array = []
	for ln in GameData.item_stat_lines(item):
		lines.append(str(ln))
	var txt := "  ".join(lines)
	if not compare_with.is_empty():
		var dmg_diff: float = float(item.get("stats", {}).get("damage", 0)) - float(compare_with.get("stats", {}).get("damage", 0))
		# no inline coloured mesh, but list affix flavor
		pass
	return txt
