class_name HelpDialog
extends PanelContainer

## Scannable Help & Guide modal explaining DiceLock's wordlists, modifiers,
## entropy math, modes, and keyboard shortcuts.

signal close_requested()


func _ready() -> void:
	custom_minimum_size = Vector2(540, 480)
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
	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 12)
	add_child(outer)

	var header := HBoxContainer.new()
	outer.add_child(header)

	var title := Label.new()
	title.text = "DiceLock Help & Guide"
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(32, 32)
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)

	_add_section(body, "EFF WORDLISTS",
		"• EFF Large (7,776 words · 5 dice/word · ~12.9 bits): Best overall security. 6 words (~77.5 bits) is recommended for master passwords.\n"
		+ "• EFF Short #1 (3–5 letter words · 4 dice/word · ~10.3 bits): Strictly short words that are fast to type on phones or TVs.\n"
		+ "• EFF Short #2 (Memorable · unique prefix · 4 dice/word · ~10.3 bits): Distinct, vivid words where every word has a unique 3-letter start for easy recall."
	)

	_add_section(body, "MODIFIERS & LIVE UPDATES",
		"• Toggling + Numbers, + Random Caps, Separator, or Word Count updates your passphrase immediately without re-rolling the dice.\n"
		+ "• Click any word button beneath your passphrase to view its 4 or 5 dice on the tray, or click '↻ Re-roll Word' to swap just that word.\n"
		+ "• Entropy (bits) measures brute-force resistance: 60+ bits is Good, 75+ bits is Strong, and 95+ bits is Vault-Grade."
	)

	_add_section(body, "CLIPBOARD & OFFLINE SECURITY",
		"• DiceLock is 100% offline and never saves generated passphrases to disk.\n"
		+ "• Clipboard Auto-Clear automatically wipes your clipboard after 15–60s, and only clears it if the clipboard still holds your copied passphrase."
	)

	_add_section(body, "MODES & TOOLS",
		"• Passphrase Mode: EFF Diceware generator with one-click Security Presets (Master Vault, Strict Website, Short Wi-Fi, Backup PIN).\n"
		+ "• Free Roll Mode: Tactile 3D dice sandbox—roll 1 to 10 unbiased CSPRNG dice with a live sum total.\n"
		+ "• Batch & Paper Card (B): Generate 3–12 passphrases at once and optionally export a clean printable HTML recovery sheet.\n"
		+ "• Mini-Tray: Shrinks DiceLock into a compact Always-on-Top corner widget."
	)

	_add_section(body, "KEYBOARD SHORTCUTS",
		"• Space — Roll Dice\n"
		+ "• C — Copy Passphrase\n"
		+ "• 1–9 — View dice for Word #1–#9\n"
		+ "• B — Open Batch & Recovery Sheet\n"
		+ "• S — Open / Close Settings\n"
		+ "• M — Mute / Unmute Sound\n"
		+ "• H — Open / Close Help\n"
		+ "• Esc — Close active panel or exit Mini mode"
	)

	var ok_btn := Button.new()
	ok_btn.text = "Got It"
	ok_btn.custom_minimum_size = Vector2(120, 36)
	ok_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	ok_btn.pressed.connect(func() -> void: close_requested.emit())
	outer.add_child(ok_btn)


func _add_section(parent: VBoxContainer, heading: String, content: String) -> void:
	var h := Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 12)
	h.modulate = Color(0.88, 0.78, 0.56, 1.0)
	parent.add_child(h)

	var lbl := Label.new()
	lbl.text = content
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.modulate = Color(0.86, 0.85, 0.82, 1.0)
	parent.add_child(lbl)
