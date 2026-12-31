class_name BatchRecoveryDialog
extends PanelContainer

## Modal for generating a batch of 5-10 CSPRNG passphrases at once, copying them,
## or exporting an offline printable HTML Paper Recovery Sheet.

signal copy_requested(text: String)
signal close_requested()

var _generator: PassphraseGenerator
var _config: PassphraseConfig
var _results: Array[PassphraseResult] = []
var _batch_count: int = 5

var _count_spin: SpinBox
var _list_box: VBoxContainer
var _status_label: Label
var _file_dialog: FileDialog


func _ready() -> void:
	custom_minimum_size = Vector2(620, 470)
	_apply_style()
	_build_ui()


func open_with(generator: PassphraseGenerator, config: PassphraseConfig) -> void:
	_generator = generator
	_config = config
	if _status_label != null:
		_status_label.text = "Generated 100% offline in memory. Nothing is saved unless you export."
	_regenerate_batch()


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
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 18
	style.content_margin_bottom = 18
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
	title.text = "Batch & Paper Recovery Sheet"
	title.add_theme_font_size_override("font_size", 19)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(32, 32)
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_btn)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 10)
	outer.add_child(controls)

	var lbl := Label.new()
	lbl.text = "Passphrases:"
	controls.add_child(lbl)

	_count_spin = SpinBox.new()
	_count_spin.min_value = 3
	_count_spin.max_value = 12
	_count_spin.value = 5
	_count_spin.value_changed.connect(func(v: float) -> void:
		_batch_count = int(v)
		_regenerate_batch()
	)
	controls.add_child(_count_spin)

	var regen_btn := Button.new()
	regen_btn.text = "Roll New Batch"
	DiceLockTheme.apply_primary_button_style(regen_btn)
	regen_btn.pressed.connect(_regenerate_batch)
	controls.add_child(regen_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(spacer)

	var copy_all_btn := Button.new()
	copy_all_btn.text = "Copy All"
	copy_all_btn.pressed.connect(_copy_all)
	controls.add_child(copy_all_btn)

	var export_btn := Button.new()
	export_btn.text = "Export Printable HTML..."
	export_btn.pressed.connect(_open_export_dialog)
	controls.add_child(export_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_box)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.modulate = Color(0.75, 0.74, 0.70, 1.0)
	_status_label.text = "Generated 100% offline in memory. Nothing is saved unless you export."
	outer.add_child(_status_label)

	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.current_file = "dicelock_recovery_sheet.html"
	_file_dialog.add_filter("*.html ; Printable HTML Recovery Sheet")
	_file_dialog.file_selected.connect(_on_export_file_selected)
	add_child(_file_dialog)


func _regenerate_batch() -> void:
	if _generator == null or _config == null:
		return
	for r in _results:
		r.clear()
	_results.clear()

	for child in _list_box.get_children():
		child.queue_free()

	var mono := DiceLockTheme.create_passphrase_font()
	for i in range(_batch_count):
		var res := _generator.generate(_config)
		_results.append(res)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_list_box.add_child(row)

		var idx_lbl := Label.new()
		idx_lbl.text = "#%d" % (i + 1)
		idx_lbl.custom_minimum_size = Vector2(28, 0)
		idx_lbl.modulate = Color(0.84, 0.67, 0.36, 1.0)
		row.add_child(idx_lbl)

		var phrase_lbl := Label.new()
		phrase_lbl.text = res.passphrase
		phrase_lbl.add_theme_font_override("font", mono)
		phrase_lbl.add_theme_font_size_override("font_size", 14)
		phrase_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		phrase_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(phrase_lbl)

		var copy_btn := Button.new()
		copy_btn.focus_mode = Control.FOCUS_NONE
		copy_btn.text = "Copy"
		copy_btn.custom_minimum_size = Vector2(64, 30)
		var captured_phrase := res.passphrase
		copy_btn.pressed.connect(func() -> void:
			copy_requested.emit(captured_phrase)
			_status_label.text = "Copied passphrase #%d to clipboard." % (i + 1)
		)
		row.add_child(copy_btn)


func _copy_all() -> void:
	if _results.is_empty():
		return
	var lines: PackedStringArray = PackedStringArray()
	for r in _results:
		lines.append(r.passphrase)
	copy_requested.emit("\n".join(lines))
	_status_label.text = "Copied all %d passphrases to clipboard." % _results.size()


func _open_export_dialog() -> void:
	_file_dialog.popup_centered_ratio(0.65)


func _on_export_file_selected(path: String) -> void:
	var err := BatchExporter.save_html(path, _results)
	if err == OK:
		_status_label.text = "Saved printable recovery card to: %s" % path
	else:
		_status_label.text = "Could not save file (error %d)." % err


func clear_secrets() -> void:
	for r in _results:
		r.clear()
	_results.clear()
	if _list_box != null:
		for child in _list_box.get_children():
			child.queue_free()
