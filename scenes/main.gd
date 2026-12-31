extends Control

## DiceLock Main Scene.
## Clean progressive-disclosure HUD over the Cozy 3D Dice Tray:
##   • Passphrase Mode (EFF Diceware + Quick Security Presets + Batch Recovery Sheet)
##   • Free Roll Mode (1–10 tactile 3D dice sandbox with live sum)
##   • Compact Mini-Tray Always-on-Top Mode

enum AppMode {
	PASSPHRASE,
	FREE_ROLL,
}

var _generator: PassphraseGenerator
var _config: PassphraseConfig
var _settings: SettingsStore
var _clipboard: ClipboardSecurity
var _audio: TrayAudio
var _current_result: PassphraseResult
var _active_pin: String = ""
var _active_word_index: int = 0
var _app_mode: AppMode = AppMode.PASSPHRASE

# Free Roll sandbox state
var _sandbox_dice_count: int = 5
var _sandbox_rolls: PackedInt32Array = PackedInt32Array()

# Mini-Tray Always-on-Top state
var _mini_mode: bool = false
var _saved_window_size: Vector2i = Vector2i(1280, 800)

var _tray: DiceTray
var _mode_passphrase_btn: Button
var _mode_freeroll_btn: Button
var _entropy_label: Label

# Passphrase mode widgets
var _passphrase_section: VBoxContainer
var _passphrase_label: Label
var _copy_button: Button
var _clear_clip_button: Button
var _presets_row: HBoxContainer
var _chips_container: HBoxContainer
var _hint_row: HBoxContainer
var _active_word_hint: Label
var _reroll_word_button: Button

# Free Roll mode widgets
var _freeroll_section: VBoxContainer
var _freeroll_total_label: Label
var _freeroll_detail_label: Label
var _freeroll_count_spin: SpinBox

# Bottom action bar widgets
var _roll_button: Button
var _instant_check: CheckButton
var _numbers_check: CheckButton
var _caps_check: CheckButton
var _batch_button: Button
var _mini_button: Button
var _mute_button: Button
var _help_button: Button
var _settings_button: Button

# Overlays
var _settings_drawer: SettingsDrawer
var _modal_backdrop: ColorRect
var _batch_dialog: BatchRecoveryDialog
var _about_dialog: AboutDialog
var _help_dialog: HelpDialog
var _syncing_quick_toggles: bool = false


func _ready() -> void:
	theme = DiceLockTheme.build_theme()

	_generator = PassphraseGenerator.new()
	_config = PassphraseConfig.new()
	_settings = SettingsStore.new()
	_settings.load_into(_config)

	_clipboard = ClipboardSecurity.new()
	_clipboard.name = "ClipboardSecurity"
	_clipboard.auto_clear_seconds = _settings.clipboard_clear_seconds
	add_child(_clipboard)
	_clipboard.copied.connect(_on_clipboard_copied)
	_clipboard.countdown_updated.connect(_on_clipboard_countdown)
	_clipboard.clipboard_cleared.connect(_on_clipboard_cleared)

	_audio = TrayAudio.new()
	_audio.name = "TrayAudio"
	_audio.muted = _settings.audio_muted
	add_child(_audio)

	_build_3d_backdrop()
	_tray.die_bounced.connect(_on_tray_die_bounced)
	_build_hud()
	_build_overlays()
	_disable_button_focus_recursive(self)

	_tray.apply_dice_skin(_settings.dice_skin)
	_tray.apply_theme(_settings.tray_theme)
	_sync_controls_from_state()
	_set_app_mode(AppMode.PASSPHRASE)

	# Initial CSPRNG passphrase on startup (instant snap so app feels snappy immediately)
	_roll_full_passphrase(true)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	# Escape closes any open modal/drawer (or exits Mini mode)
	if event.keycode == KEY_ESCAPE:
		if _is_any_modal_open():
			_close_modals()
			get_viewport().set_input_as_handled()
		elif _settings_drawer.visible:
			_settings_drawer.visible = false
			get_viewport().set_input_as_handled()
		elif _mini_mode:
			_toggle_mini_mode()
			get_viewport().set_input_as_handled()
		return

	if _is_any_modal_open():
		if event.keycode == KEY_H and _help_dialog.visible:
			_close_modals()
			get_viewport().set_input_as_handled()
		return

	# Global shortcuts when no modal is blocking
	if event.keycode == KEY_SPACE:
		_on_roll_pressed()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_C and not event.ctrl_pressed and not event.meta_pressed:
		if _app_mode == AppMode.PASSPHRASE:
			_copy_current_passphrase()
			get_viewport().set_input_as_handled()
	elif event.keycode == KEY_S and not event.ctrl_pressed and not event.meta_pressed:
		_toggle_settings_drawer()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_B and not event.ctrl_pressed and not event.meta_pressed:
		_open_batch_dialog()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_M and not event.ctrl_pressed and not event.meta_pressed:
		_toggle_mute()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_H and not event.ctrl_pressed and not event.meta_pressed:
		_open_help_dialog()
		get_viewport().set_input_as_handled()
	elif _app_mode == AppMode.PASSPHRASE and event.keycode >= KEY_1 and event.keycode <= KEY_9:
		var idx := int(event.keycode - KEY_1)
		if _current_result != null and idx < _current_result.entries.size():
			_select_word_chip(idx)
			get_viewport().set_input_as_handled()


func _build_3d_backdrop() -> void:
	var vp_container := SubViewportContainer.new()
	vp_container.name = "TrayViewportContainer"
	vp_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	vp_container.stretch = true
	add_child(vp_container)

	var vp := SubViewport.new()
	vp.name = "TrayViewport"
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp_container.add_child(vp)

	_tray = DiceTray.new()
	_tray.name = "DiceTray"
	vp.add_child(_tray)


func _build_hud() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root_vbox)

	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.08, 0.08, 0.095, 0.88)
	card_style.border_width_left = 1
	card_style.border_width_right = 1
	card_style.border_width_top = 1
	card_style.border_width_bottom = 1
	card_style.border_color = Color(0.32, 0.29, 0.25, 0.62)
	card_style.corner_radius_top_left = 14
	card_style.corner_radius_top_right = 14
	card_style.corner_radius_bottom_left = 14
	card_style.corner_radius_bottom_right = 14
	card_style.content_margin_left = 18
	card_style.content_margin_right = 18
	card_style.content_margin_top = 12
	card_style.content_margin_bottom = 12

	# --- TOP HERO CARD ---
	var top_panel := PanelContainer.new()
	top_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_panel.add_theme_stylebox_override("panel", card_style)
	root_vbox.add_child(top_panel)

	var top_vbox := VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 8)
	top_panel.add_child(top_vbox)

	# Header: Brand + 3-Tab Mode Pill Bar + Entropy Badge
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	top_vbox.add_child(header_row)

	var title := Label.new()
	title.text = "DiceLock"
	title.add_theme_font_size_override("font_size", 15)
	title.modulate = Color(0.90, 0.78, 0.52, 1.0)
	header_row.add_child(title)

	var sep_dot := Label.new()
	sep_dot.text = "·"
	sep_dot.modulate = Color(0.55, 0.53, 0.50, 0.8)
	header_row.add_child(sep_dot)

	_mode_passphrase_btn = _make_mode_tab("Passphrase", AppMode.PASSPHRASE)
	_mode_freeroll_btn = _make_mode_tab("Free Roll", AppMode.FREE_ROLL)
	header_row.add_child(_mode_passphrase_btn)
	header_row.add_child(_mode_freeroll_btn)

	var hdr_spacer := Control.new()
	hdr_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(hdr_spacer)

	_entropy_label = Label.new()
	_entropy_label.add_theme_font_size_override("font_size", 14)
	header_row.add_child(_entropy_label)

	# --- SECTION 1: PASSPHRASE MODE ---
	_passphrase_section = VBoxContainer.new()
	_passphrase_section.add_theme_constant_override("separation", 8)
	top_vbox.add_child(_passphrase_section)

	var phrase_row := HBoxContainer.new()
	phrase_row.add_theme_constant_override("separation", 10)
	_passphrase_section.add_child(phrase_row)

	_passphrase_label = Label.new()
	_passphrase_label.add_theme_font_override("font", DiceLockTheme.create_passphrase_font())
	_passphrase_label.add_theme_font_size_override("font_size", 24)
	_passphrase_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_passphrase_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phrase_row.add_child(_passphrase_label)

	_copy_button = Button.new()
	_copy_button.text = "Copy (C)"
	_copy_button.custom_minimum_size = Vector2(130, 40)
	DiceLockTheme.apply_primary_button_style(_copy_button)
	_copy_button.pressed.connect(_copy_current_passphrase)
	phrase_row.add_child(_copy_button)

	_clear_clip_button = Button.new()
	_clear_clip_button.text = "Clear"
	_clear_clip_button.tooltip_text = "Clear clipboard immediately"
	_clear_clip_button.custom_minimum_size = Vector2(64, 40)
	_clear_clip_button.visible = false
	_clear_clip_button.pressed.connect(func() -> void: _clipboard.clear_if_unchanged())
	phrase_row.add_child(_clear_clip_button)

	# Quick Security Presets strip
	_presets_row = HBoxContainer.new()
	_presets_row.add_theme_constant_override("separation", 6)
	_passphrase_section.add_child(_presets_row)

	var preset_lbl := Label.new()
	preset_lbl.text = "Presets:"
	preset_lbl.add_theme_font_size_override("font_size", 12)
	preset_lbl.modulate = Color(0.68, 0.66, 0.62, 1.0)
	_presets_row.add_child(preset_lbl)

	_add_preset_btn("Master Vault", func() -> void: _apply_preset("vault"))
	_add_preset_btn("Strict Website", func() -> void: _apply_preset("strict"))
	_add_preset_btn("Short Wi-Fi", func() -> void: _apply_preset("wifi"))
	_add_preset_btn("Backup PIN", func() -> void: _apply_preset("pin"))

	_chips_container = HBoxContainer.new()
	_chips_container.add_theme_constant_override("separation", 6)
	_passphrase_section.add_child(_chips_container)

	_hint_row = HBoxContainer.new()
	_hint_row.add_theme_constant_override("separation", 10)
	_passphrase_section.add_child(_hint_row)

	_active_word_hint = Label.new()
	_active_word_hint.add_theme_font_size_override("font_size", 12)
	_active_word_hint.modulate = Color(0.74, 0.72, 0.68, 0.92)
	_active_word_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_row.add_child(_active_word_hint)

	_reroll_word_button = Button.new()
	_reroll_word_button.text = "↻ Re-roll Word"
	_reroll_word_button.custom_minimum_size = Vector2(118, 26)
	_reroll_word_button.pressed.connect(func() -> void: _reroll_single_word(_active_word_index))
	_hint_row.add_child(_reroll_word_button)

	# --- SECTION 2: FREE ROLL DICE SANDBOX ---
	_freeroll_section = VBoxContainer.new()
	_freeroll_section.add_theme_constant_override("separation", 8)
	_freeroll_section.visible = false
	top_vbox.add_child(_freeroll_section)

	var fr_row := HBoxContainer.new()
	fr_row.add_theme_constant_override("separation", 12)
	_freeroll_section.add_child(fr_row)

	_freeroll_total_label = Label.new()
	_freeroll_total_label.add_theme_font_override("font", DiceLockTheme.create_passphrase_font())
	_freeroll_total_label.add_theme_font_size_override("font_size", 24)
	_freeroll_total_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_freeroll_total_label.text = "Total: —"
	fr_row.add_child(_freeroll_total_label)

	var dc_lbl := Label.new()
	dc_lbl.text = "Dice (1–10):"
	fr_row.add_child(dc_lbl)

	_freeroll_count_spin = SpinBox.new()
	_freeroll_count_spin.min_value = 1
	_freeroll_count_spin.max_value = 10
	_freeroll_count_spin.value = _sandbox_dice_count
	_freeroll_count_spin.value_changed.connect(func(v: float) -> void:
		_sandbox_dice_count = int(v)
		_audio.play_ui_tick()
	)
	fr_row.add_child(_freeroll_count_spin)

	_freeroll_detail_label = Label.new()
	_freeroll_detail_label.add_theme_font_size_override("font_size", 13)
	_freeroll_detail_label.modulate = Color(0.76, 0.74, 0.70, 1.0)
	_freeroll_detail_label.text = "Press Space or Roll Dice for an unbiased CSPRNG tabletop roll."
	_freeroll_section.add_child(_freeroll_detail_label)

	# --- SPACER for 3D Dice Tray ---
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(spacer)

	# --- BOTTOM ACTION BAR ---
	var bottom_panel := PanelContainer.new()
	bottom_panel.add_theme_stylebox_override("panel", card_style)
	root_vbox.add_child(bottom_panel)

	var bottom_hbox := HBoxContainer.new()
	bottom_hbox.add_theme_constant_override("separation", 10)
	bottom_panel.add_child(bottom_hbox)

	_roll_button = Button.new()
	_roll_button.text = "Roll Dice (Space)"
	_roll_button.custom_minimum_size = Vector2(160, 42)
	DiceLockTheme.apply_primary_button_style(_roll_button)
	_roll_button.pressed.connect(_on_roll_pressed)
	bottom_hbox.add_child(_roll_button)

	_instant_check = CheckButton.new()
	_instant_check.text = "Instant"
	_instant_check.toggled.connect(_on_instant_toggled)
	bottom_hbox.add_child(_instant_check)

	_numbers_check = CheckButton.new()
	_numbers_check.text = "+ Numbers"
	_numbers_check.toggled.connect(_on_numbers_toggled)
	bottom_hbox.add_child(_numbers_check)

	_caps_check = CheckButton.new()
	_caps_check.text = "+ Random Caps"
	_caps_check.toggled.connect(_on_caps_toggled)
	bottom_hbox.add_child(_caps_check)

	var bar_spacer := Control.new()
	bar_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_hbox.add_child(bar_spacer)

	_batch_button = Button.new()
	_batch_button.text = "Batch (B)"
	_batch_button.tooltip_text = "Batch passphrases & printable offline recovery card (B)"
	_batch_button.custom_minimum_size = Vector2(88, 38)
	_batch_button.pressed.connect(_open_batch_dialog)
	bottom_hbox.add_child(_batch_button)

	_mini_button = Button.new()
	_mini_button.text = "Mini"
	_mini_button.tooltip_text = "Toggle compact Always-on-Top mini-tray window"
	_mini_button.custom_minimum_size = Vector2(58, 38)
	_mini_button.pressed.connect(_toggle_mini_mode)
	bottom_hbox.add_child(_mini_button)

	_mute_button = Button.new()
	_mute_button.custom_minimum_size = Vector2(82, 38)
	_mute_button.tooltip_text = "Mute / Unmute sound (M)"
	_mute_button.pressed.connect(_toggle_mute)
	bottom_hbox.add_child(_mute_button)

	_help_button = Button.new()
	_help_button.text = "?"
	_help_button.custom_minimum_size = Vector2(36, 38)
	_help_button.tooltip_text = "Help & Guide (H)"
	_help_button.pressed.connect(_open_help_dialog)
	bottom_hbox.add_child(_help_button)

	_settings_button = Button.new()
	_settings_button.text = "Settings (S)"
	_settings_button.custom_minimum_size = Vector2(104, 38)
	_settings_button.pressed.connect(_toggle_settings_drawer)
	bottom_hbox.add_child(_settings_button)


func _make_mode_tab(label_text: String, target_mode: AppMode) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0, 28)
	btn.pressed.connect(func() -> void:
		_audio.play_ui_tick()
		_set_app_mode(target_mode)
	)
	return btn


func _add_preset_btn(label_text: String, callback: Callable) -> void:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0, 26)
	btn.add_theme_font_size_override("font_size", 12)
	btn.pressed.connect(callback)
	_presets_row.add_child(btn)


func _build_overlays() -> void:
	# Right-side collapsible Settings Drawer
	_settings_drawer = SettingsDrawer.new()
	_settings_drawer.name = "SettingsDrawer"
	_settings_drawer.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_settings_drawer.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_settings_drawer.offset_left = -370
	_settings_drawer.offset_right = 0
	_settings_drawer.offset_top = 0
	_settings_drawer.offset_bottom = 0
	_settings_drawer.visible = false
	add_child(_settings_drawer)

	_settings_drawer.bind_state(
		_config,
		_settings.dice_skin,
		_settings.tray_theme,
		_settings.clipboard_clear_seconds
	)
	_settings_drawer.modifier_changed.connect(_on_drawer_modifier_changed)
	_settings_drawer.number_position_changed.connect(_on_drawer_number_position_changed)
	_settings_drawer.word_count_changed.connect(_on_drawer_word_count_changed)
	_settings_drawer.wordlist_changed.connect(_on_drawer_wordlist_changed)
	_settings_drawer.appearance_changed.connect(_on_appearance_changed)
	_settings_drawer.clipboard_clear_changed.connect(_on_clipboard_clear_changed)
	_settings_drawer.about_requested.connect(_open_about_dialog)
	_settings_drawer.close_requested.connect(func() -> void: _settings_drawer.visible = false)

	# Modal dim backdrop for Batch, Help, and About dialogs
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.name = "ModalBackdrop"
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.0, 0.0, 0.0, 0.60)
	_modal_backdrop.visible = false
	add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(center)

	_batch_dialog = BatchRecoveryDialog.new()
	_batch_dialog.name = "BatchRecoveryDialog"
	_batch_dialog.visible = false
	_batch_dialog.copy_requested.connect(func(txt: String) -> void:
		_clipboard.copy_secret(txt)
		_audio.play_copy_chime()
	)
	_batch_dialog.close_requested.connect(_close_modals)
	center.add_child(_batch_dialog)

	_about_dialog = AboutDialog.new()
	_about_dialog.name = "AboutDialog"
	_about_dialog.visible = false
	_about_dialog.close_requested.connect(_close_modals)
	center.add_child(_about_dialog)

	_help_dialog = HelpDialog.new()
	_help_dialog.name = "HelpDialog"
	_help_dialog.visible = false
	_help_dialog.close_requested.connect(_close_modals)
	center.add_child(_help_dialog)


func _set_app_mode(mode: AppMode) -> void:
	_app_mode = mode
	_passphrase_section.visible = (mode == AppMode.PASSPHRASE)
	_freeroll_section.visible = (mode == AppMode.FREE_ROLL)

	# Highlight active mode tab cleanly
	var active_mod := Color(1.0, 0.88, 0.56, 1.0)
	var inactive_mod := Color(0.72, 0.70, 0.67, 1.0)
	_mode_passphrase_btn.modulate = active_mod if mode == AppMode.PASSPHRASE else inactive_mod
	_mode_freeroll_btn.modulate = active_mod if mode == AppMode.FREE_ROLL else inactive_mod

	# Show mode-relevant controls on the bottom bar
	_numbers_check.visible = (mode == AppMode.PASSPHRASE and not _mini_mode)
	_caps_check.visible = (mode == AppMode.PASSPHRASE and not _mini_mode)
	_roll_button.visible = true
	_instant_check.visible = not _mini_mode

	if mode == AppMode.PASSPHRASE:
		_refresh_hud()
		if _current_result != null and _active_word_index < _current_result.entries.size():
			_tray.roll_to_values(_current_result.entries[_active_word_index].dice_rolls, true)
	elif mode == AppMode.FREE_ROLL:
		_entropy_label.text = "CSPRNG Sandbox"
		_entropy_label.modulate = Color(0.84, 0.76, 0.56, 1.0)
		if _sandbox_rolls.is_empty():
			_roll_sandbox(true)


func _apply_preset(preset_id: String) -> void:
	_audio.play_ui_tick()
	match preset_id:
		"vault":
			_config.wordlist = WordlistManager.ListType.LARGE
			_config.word_count = 7
			_config.capitalization = PassphraseConfig.CapitalizationMode.LOWERCASE
			_config.include_number_group = false
			_config.separator = PassphraseConfig.SeparatorMode.HYPHEN
		"strict":
			_config.wordlist = WordlistManager.ListType.LARGE
			_config.word_count = 4
			_config.capitalization = PassphraseConfig.CapitalizationMode.RANDOM_WORDS
			_config.include_number_group = true
			_config.number_digits = 3
			_config.number_position = PassphraseConfig.NumberPosition.END
			_config.separator = PassphraseConfig.SeparatorMode.RANDOM_SYMBOL
		"wifi":
			_config.wordlist = WordlistManager.ListType.SHORT_1
			_config.word_count = 3
			_config.capitalization = PassphraseConfig.CapitalizationMode.TITLE_CASE
			_config.include_number_group = true
			_config.number_digits = 4
			_config.number_position = PassphraseConfig.NumberPosition.END
			_config.separator = PassphraseConfig.SeparatorMode.HYPHEN
		"pin":
			# Generates a clean 6-digit CSPRNG PIN directly without auto-copying
			_active_pin = _generator.csprng.rand_digit_string(6)
			_passphrase_label.text = _active_pin
			_entropy_label.text = "19.9 bits · 6-Digit CSPRNG PIN"
			_entropy_label.modulate = Color(0.94, 0.80, 0.45, 1.0)
			_active_word_hint.text = "6-digit unbiased OS CSPRNG PIN · Click Copy (C) to copy or Roll Dice for words"
			_reroll_word_button.visible = false
			if not _clipboard._active:
				_copy_button.text = "Copy (C)"
			for child in _chips_container.get_children():
				child.queue_free()
			return

	_active_pin = ""
	_sync_controls_from_state()
	# Generate matching passphrase in place without spinning the 3D dice
	_current_result = _generator.generate(_config)
	_active_word_index = 0
	_refresh_hud()
	_settings.save_from(_config)


func _on_roll_pressed() -> void:
	if _app_mode == AppMode.FREE_ROLL:
		_roll_sandbox(_settings.instant_mode)
	else:
		_roll_full_passphrase(_settings.instant_mode)


func _roll_sandbox(instant: bool) -> void:
	_sandbox_rolls = _generator.csprng.roll_dice(_sandbox_dice_count)
	var sum := 0
	var parts: PackedStringArray = PackedStringArray()
	for r in _sandbox_rolls:
		sum += r
		parts.append(str(r))
	_freeroll_total_label.text = "Total: %d" % sum
	_freeroll_detail_label.text = "%dd6 rolls: [ %s ]" % [_sandbox_rolls.size(), " + ".join(parts)]
	_tray.roll_to_values(_sandbox_rolls, instant)


func _toggle_mini_mode() -> void:
	_audio.play_ui_tick()
	_mini_mode = not _mini_mode
	_settings_drawer.visible = false
	_close_modals()

	var win := get_window()
	var dpi_scale := maxf(1.0, DisplayServer.screen_get_scale(win.current_screen))

	# Hide secondary chrome first so layout min-size shrinks before resizing the window
	_presets_row.visible = not _mini_mode
	_chips_container.visible = not _mini_mode
	_hint_row.visible = not _mini_mode
	_batch_button.visible = not _mini_mode
	_help_button.visible = not _mini_mode
	_mute_button.visible = not _mini_mode
	_instant_check.visible = not _mini_mode
	_numbers_check.visible = (not _mini_mode and _app_mode == AppMode.PASSPHRASE)
	_caps_check.visible = (not _mini_mode and _app_mode == AppMode.PASSPHRASE)

	if _mini_mode:
		if win.mode != Window.MODE_WINDOWED:
			win.mode = Window.MODE_WINDOWED
		_saved_window_size = win.size
		win.min_size = Vector2i(int(540.0 * dpi_scale), int(380.0 * dpi_scale))
		win.size = Vector2i(int(640.0 * dpi_scale), int(460.0 * dpi_scale))
		win.always_on_top = true
		_mini_button.text = "Full"
	else:
		win.always_on_top = false
		win.min_size = Vector2i(int(960.0 * dpi_scale), int(640.0 * dpi_scale))
		win.size = _saved_window_size
		_mini_button.text = "Mini"


func _sync_controls_from_state() -> void:
	_syncing_quick_toggles = true
	_instant_check.button_pressed = _settings.instant_mode
	_numbers_check.button_pressed = _config.include_number_group
	_caps_check.button_pressed = (_config.capitalization != PassphraseConfig.CapitalizationMode.LOWERCASE)
	_mute_button.text = "Muted (M)" if _settings.audio_muted else "Sound (M)"
	_syncing_quick_toggles = false

	_settings_drawer.sync_from_state(
		_settings.dice_skin,
		_settings.tray_theme,
		_settings.clipboard_clear_seconds
	)


func _roll_full_passphrase(instant: bool) -> void:
	_active_pin = ""
	_current_result = _generator.generate(_config)
	_active_word_index = 0
	_refresh_hud()
	if _current_result.entries.size() > 0:
		_tray.roll_to_values(_current_result.entries[_active_word_index].dice_rolls, instant)


func _select_word_chip(index: int) -> void:
	if _current_result == null or index < 0 or index >= _current_result.entries.size():
		return
	_active_word_index = index
	_refresh_hud()
	_tray.roll_to_values(_current_result.entries[index].dice_rolls, true)


func _reroll_single_word(index: int) -> void:
	if _current_result == null or index < 0 or index >= _current_result.entries.size():
		return
	_active_word_index = index
	_current_result = _generator.reroll_word(_current_result, index, _config)
	_refresh_hud()
	_tray.roll_to_values(_current_result.entries[index].dice_rolls, _settings.instant_mode)


func _on_instant_toggled(enabled: bool) -> void:
	if _syncing_quick_toggles:
		return
	_settings.instant_mode = enabled
	_settings.save_from(_config)


func _on_numbers_toggled(enabled: bool) -> void:
	if _syncing_quick_toggles:
		return
	_audio.play_ui_tick()
	_config.include_number_group = enabled
	if _current_result != null:
		_generator.reapply_modifiers(_current_result, _config, false, true)
		_refresh_hud()
	_sync_controls_from_state()
	_settings.save_from(_config)


func _on_caps_toggled(enabled: bool) -> void:
	if _syncing_quick_toggles:
		return
	_audio.play_ui_tick()
	_config.capitalization = (
		PassphraseConfig.CapitalizationMode.RANDOM_WORDS
		if enabled
		else PassphraseConfig.CapitalizationMode.LOWERCASE
	)
	if _current_result != null:
		_generator.reapply_modifiers(_current_result, _config, true, false)
		_refresh_hud()
	_sync_controls_from_state()
	_settings.save_from(_config)


func _toggle_mute() -> void:
	_settings.audio_muted = not _settings.audio_muted
	_audio.set_muted(_settings.audio_muted)
	_sync_controls_from_state()
	if not _audio.muted:
		_audio.play_ui_tick()
	_settings.save_from(_config)


func _on_tray_die_bounced(strength: float, _surface: String) -> void:
	_audio.play_bounce(strength, _settings.dice_skin)


func _on_drawer_modifier_changed(preserve_number: bool, preserve_caps: bool) -> void:
	if _current_result != null:
		_generator.reapply_modifiers(_current_result, _config, preserve_number, preserve_caps)
		_refresh_hud()
	_sync_controls_from_state()
	_settings.save_from(_config)


func _on_drawer_number_position_changed() -> void:
	if _current_result != null:
		_current_result.number_slot_index = -1
		_generator.reapply_modifiers(_current_result, _config, true, true)
		_refresh_hud()
	_sync_controls_from_state()
	_settings.save_from(_config)


func _on_drawer_word_count_changed() -> void:
	if _current_result != null:
		_generator.adjust_word_count(_current_result, _config)
		if _active_word_index >= _current_result.entries.size():
			_active_word_index = max(0, _current_result.entries.size() - 1)
		_refresh_hud()
	_settings.save_from(_config)


func _on_drawer_wordlist_changed() -> void:
	_current_result = _generator.generate(_config)
	_active_word_index = 0
	_refresh_hud()
	_settings.save_from(_config)


func _on_appearance_changed(skin: TrayThemeLibrary.DiceSkin, theme_id: TrayThemeLibrary.TrayTheme) -> void:
	_settings.dice_skin = skin
	_settings.tray_theme = theme_id
	_tray.apply_dice_skin(skin)
	_tray.apply_theme(theme_id)
	_settings.save_from(_config)


func _on_clipboard_clear_changed(seconds: int) -> void:
	_settings.clipboard_clear_seconds = seconds
	_clipboard.auto_clear_seconds = seconds
	_settings.save_from(_config)


func _toggle_settings_drawer() -> void:
	if _mini_mode:
		_toggle_mini_mode()
	_close_modals()
	if _settings_drawer.visible:
		_settings_drawer.visible = false
	else:
		_sync_controls_from_state()
		_settings_drawer.modulate.a = 0.0
		_settings_drawer.visible = true
		var tw := create_tween()
		tw.tween_property(_settings_drawer, "modulate:a", 1.0, 0.16).set_ease(Tween.EASE_OUT)


func _open_batch_dialog() -> void:
	if _mini_mode:
		_toggle_mini_mode()
	_settings_drawer.visible = false
	_close_modals()
	_batch_dialog.open_with(_generator, _config)
	_disable_button_focus_recursive(_batch_dialog)
	_batch_dialog.visible = true
	_modal_backdrop.visible = true


func _open_about_dialog() -> void:
	if _mini_mode:
		_toggle_mini_mode()
	_settings_drawer.visible = false
	_close_modals()
	_about_dialog.visible = true
	_modal_backdrop.visible = true


func _open_help_dialog() -> void:
	if _mini_mode:
		_toggle_mini_mode()
	_settings_drawer.visible = false
	_close_modals()
	_help_dialog.visible = true
	_modal_backdrop.visible = true


func _is_any_modal_open() -> bool:
	return _batch_dialog.visible or _about_dialog.visible or _help_dialog.visible


func _close_modals() -> void:
	_batch_dialog.visible = false
	_batch_dialog.clear_secrets()
	_about_dialog.visible = false
	_help_dialog.visible = false
	_modal_backdrop.visible = false


func _refresh_hud() -> void:
	_active_pin = ""
	if not _clipboard._active:
		_copy_button.text = "Copy (C)"
	if _current_result == null:
		return

	_passphrase_label.text = _current_result.passphrase
	if _app_mode == AppMode.PASSPHRASE:
		_entropy_label.text = "%.1f bits · %s" % [_current_result.entropy_bits, _current_result.strength_label]
		_entropy_label.modulate = _entropy_color(_current_result.entropy_bits)
		_entropy_label.tooltip_text = "%d words from %s" % [
			_current_result.entries.size(),
			_generator.wordlists.get_display_name(_config.wordlist),
		]

	for child in _chips_container.get_children():
		child.queue_free()

	for i in range(_current_result.entries.size()):
		var entry := _current_result.entries[i]
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = "%s [%s]" % [entry.display_word, entry.dice_key]
		btn.tooltip_text = "Click (or press %d) to view dice for word #%d" % [i + 1, i + 1]
		if i == _active_word_index:
			btn.modulate = Color(1.0, 0.91, 0.62, 1.0)
		var captured_idx := i
		btn.pressed.connect(func() -> void: _select_word_chip(captured_idx))
		_chips_container.add_child(btn)

	if _active_word_index < _current_result.entries.size():
		var active := _current_result.entries[_active_word_index]
		_active_word_hint.text = "Showing dice for Word #%d: \"%s\" (%s) · Click any word above to view its dice" % [
			_active_word_index + 1,
			active.display_word,
			active.dice_key,
		]
		_reroll_word_button.visible = true
	else:
		_active_word_hint.text = ""
		_reroll_word_button.visible = false


static func _entropy_color(bits: float) -> Color:
	if bits < 40.0:
		return Color(0.95, 0.42, 0.42, 1.0)
	elif bits < 60.0:
		return Color(0.96, 0.70, 0.36, 1.0)
	elif bits < 75.0:
		return Color(0.94, 0.88, 0.45, 1.0)
	elif bits < 95.0:
		return Color(0.52, 0.90, 0.62, 1.0)
	else:
		return Color(0.48, 0.88, 0.96, 1.0)


func _copy_current_passphrase() -> void:
	var secret := _active_pin if not _active_pin.is_empty() else (_current_result.passphrase if _current_result != null else "")
	if not secret.is_empty():
		_clipboard.copy_secret(secret)
		_audio.play_copy_chime()


func _on_clipboard_copied(clear_secs: int) -> void:
	if clear_secs > 0:
		_copy_button.text = "Copied! (%ds)" % clear_secs
		_clear_clip_button.visible = true
	else:
		_copy_button.text = "Copied!"
		_clear_clip_button.visible = false


func _on_clipboard_countdown(seconds_remaining: float) -> void:
	_copy_button.text = "Copied! (%ds)" % ceili(seconds_remaining)


func _on_clipboard_cleared() -> void:
	_copy_button.text = "Copy (C)"
	_clear_clip_button.visible = false


## Prevents buttons, toggles, dropdowns, and sliders from trapping keyboard focus
## so Space always rolls the dice cleanly without re-triggering the last clicked button.
static func _disable_button_focus_recursive(node: Node) -> void:
	if node is BaseButton or node is Slider:
		(node as Control).focus_mode = Control.FOCUS_NONE
	elif node is SpinBox:
		var spin := node as SpinBox
		var le := spin.get_line_edit()
		if le != null and not spin.has_meta("_auto_blur_wired"):
			spin.set_meta("_auto_blur_wired", true)
			le.focus_mode = Control.FOCUS_CLICK
			spin.value_changed.connect(func(_v: float) -> void: le.call_deferred("release_focus"))
	for child in node.get_children():
		_disable_button_focus_recursive(child)


func _exit_tree() -> void:
	_active_pin = ""
	if _generator != null and _generator.csprng != null:
		_generator.csprng.clear_buffer()
	if _current_result != null:
		_current_result.clear()
	if _batch_dialog != null:
		_batch_dialog.clear_secrets()
