class_name AboutDialog
extends PanelContainer

## Displays DiceLock's offline security guarantee, CSPRNG architecture, and EFF CC-BY attribution.

signal close_requested()


func _ready() -> void:
	custom_minimum_size = Vector2(480, 0)
	_apply_style()
	_build_ui()


func _apply_style() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.095, 0.96)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.42, 0.36, 0.26, 0.85)
	style.corner_radius_top_left = 14
	style.corner_radius_top_right = 14
	style.corner_radius_bottom_left = 14
	style.corner_radius_bottom_right = 14
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	add_theme_stylebox_override("panel", style)


func _build_ui() -> void:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)

	var title := Label.new()
	title.text = "About DiceLock"
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(32, 32)
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_btn)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 13)
	body.modulate = Color(0.86, 0.85, 0.82, 1.0)
	body.text = (
		"100% Offline Security\n"
		+ "DiceLock makes zero network connections and never writes generated passphrases or dice rolls to disk.\n\n"
		+ "Cryptographic Randomness (CSPRNG)\n"
		+ "All dice rolls, number groups, random capitalizations, and random symbol separators are drawn from your operating system's cryptographically secure random generator via Godot's Crypto.generate_random_bytes() with unbiased rejection sampling. The 3D dice animation is synced to display the CSPRNG result.\n\n"
		+ "EFF Diceware Wordlist Attribution\n"
		+ "Bundled wordlists (EFF Large List, Short List #1, and Short List #2) are created by the Electronic Frontier Foundation (https://www.eff.org/dice) and licensed under Creative Commons Attribution 3.0 United States (CC BY 3.0 US). Used unmodified.\n"
		+ "DiceLock is an independent project and is not affiliated with or endorsed by the EFF.\n\n"
		+ "Free & Open Source (GPL-3.0)\n"
		+ "DiceLock is 100% free and open source. If you use and enjoy this app, please consider making a small donation to your local food bank."
	)
	vbox.add_child(body)

	var ok_btn := Button.new()
	ok_btn.text = "Close"
	ok_btn.custom_minimum_size = Vector2(120, 36)
	ok_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	ok_btn.pressed.connect(func() -> void: close_requested.emit())
	vbox.add_child(ok_btn)
