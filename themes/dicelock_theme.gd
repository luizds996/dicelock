class_name DiceLockTheme
extends RefCounted

## Builds DiceLock's cohesive warm dark-glass & gold-accented Godot UI Theme
## plus monospace passphrase font helper for unmistakable 0/O and 1/l/I legibility.


static func build_theme() -> Theme:
	var theme := Theme.new()

	var text_primary := Color(0.95, 0.93, 0.89, 1.0)
	var text_muted := Color(0.72, 0.70, 0.66, 1.0)
	var gold_accent := Color(0.84, 0.67, 0.36, 1.0)
	var gold_hover := Color(0.92, 0.76, 0.45, 1.0)

	# Default clean sans font
	var ui_font := SystemFont.new()
	ui_font.font_names = PackedStringArray(["Inter", "SF Pro Text", "Segoe UI", "Ubuntu", "Cantarell", "Sans-Serif"])
	ui_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	theme.default_font = ui_font
	theme.default_font_size = 14

	# --- Button styles ---
	var btn_normal := _make_box(Color(0.15, 0.145, 0.14, 0.92), Color(0.32, 0.29, 0.25, 0.75), 9, 1, 12, 7)
	var btn_hover := _make_box(Color(0.21, 0.195, 0.18, 0.98), gold_accent, 9, 1, 12, 7)
	var btn_pressed := _make_box(Color(0.11, 0.105, 0.10, 0.98), gold_hover, 9, 1, 12, 7)
	var btn_disabled := _make_box(Color(0.11, 0.11, 0.115, 0.55), Color(0.22, 0.21, 0.20, 0.4), 9, 1, 12, 7)
	var btn_focus := _make_box(Color(0.18, 0.17, 0.16, 0.95), gold_hover, 9, 2, 12, 7)

	for cls in ["Button", "OptionButton", "CheckButton"]:
		theme.set_stylebox("normal", cls, btn_normal)
		theme.set_stylebox("hover", cls, btn_hover)
		theme.set_stylebox("pressed", cls, btn_pressed)
		theme.set_stylebox("hover_pressed", cls, btn_pressed)
		theme.set_stylebox("disabled", cls, btn_disabled)
		theme.set_stylebox("focus", cls, btn_focus)
		theme.set_color("font_color", cls, text_primary)
		theme.set_color("font_hover_color", cls, Color(1.0, 0.98, 0.94, 1.0))
		theme.set_color("font_pressed_color", cls, gold_hover)
		theme.set_color("font_disabled_color", cls, Color(0.50, 0.49, 0.47, 0.8))

	# --- PopupMenu (OptionButton dropdowns) ---
	var popup_bg := _make_box(Color(0.10, 0.10, 0.115, 0.98), Color(0.36, 0.32, 0.26, 0.85), 10, 1, 8, 8)
	var popup_hover := _make_box(Color(0.23, 0.20, 0.16, 0.95), gold_accent, 6, 1, 8, 4)
	theme.set_stylebox("panel", "PopupMenu", popup_bg)
	theme.set_stylebox("hover", "PopupMenu", popup_hover)
	theme.set_color("font_color", "PopupMenu", text_primary)
	theme.set_color("font_hover_color", "PopupMenu", Color(1.0, 0.97, 0.90, 1.0))

	# --- HSlider ---
	var slider_bg := _make_box(Color(0.18, 0.17, 0.16, 1.0), Color(0.28, 0.26, 0.24, 0.7), 4, 1, 0, 4)
	var slider_fill := _make_box(gold_accent, gold_hover, 4, 0, 0, 4)
	theme.set_stylebox("slider", "HSlider", slider_bg)
	theme.set_stylebox("grabber_area", "HSlider", slider_fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)

	# --- LineEdit (SpinBox input) ---
	var input_bg := _make_box(Color(0.11, 0.11, 0.12, 0.95), Color(0.32, 0.29, 0.25, 0.8), 7, 1, 8, 5)
	var input_focus := _make_box(Color(0.13, 0.125, 0.13, 1.0), gold_accent, 7, 1, 8, 5)
	theme.set_stylebox("normal", "LineEdit", input_bg)
	theme.set_stylebox("focus", "LineEdit", input_focus)
	theme.set_color("font_color", "LineEdit", text_primary)

	# --- HSeparator ---
	var sep := StyleBoxLine.new()
	sep.color = Color(0.30, 0.28, 0.25, 0.55)
	sep.thickness = 1
	theme.set_stylebox("separator", "HSeparator", sep)

	# --- Label ---
	theme.set_color("font_color", "Label", text_primary)

	# --- TooltipPanel ---
	var tip_bg := _make_box(Color(0.09, 0.09, 0.10, 0.96), gold_accent, 8, 1, 10, 6)
	theme.set_stylebox("panel", "TooltipPanel", tip_bg)
	theme.set_color("font_color", "TooltipLabel", text_muted)

	return theme


static func apply_primary_button_style(btn: Button) -> void:
	var normal := _make_box(Color(0.68, 0.50, 0.22, 0.96), Color(0.92, 0.76, 0.44, 0.9), 10, 1, 16, 8)
	var hover := _make_box(Color(0.78, 0.59, 0.28, 1.0), Color(0.98, 0.85, 0.56, 1.0), 10, 1, 16, 8)
	var pressed := _make_box(Color(0.56, 0.41, 0.17, 1.0), Color(0.88, 0.72, 0.40, 1.0), 10, 1, 16, 8)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_color", Color(0.09, 0.07, 0.05, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(0.06, 0.05, 0.03, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.10, 0.08, 0.05, 1.0))


static func create_passphrase_font() -> SystemFont:
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray([
		"JetBrains Mono",
		"SF Mono",
		"Cascadia Code",
		"Fira Code",
		"DejaVu Sans Mono",
		"Menlo",
		"Consolas",
		"Monospace",
	])
	mono.font_weight = 500
	mono.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return mono


static func _make_box(
	bg: Color,
	border: Color,
	radius: int,
	border_w: int,
	pad_x: int,
	pad_y: int
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb
