class_name SettingsDrawer
extends PanelContainer

## Collapsible right-side settings drawer for DiceLock.
## Changing modifiers updates the passphrase in place without rolling dice.

signal modifier_changed(preserve_number: bool, preserve_caps: bool)
signal number_position_changed()
signal word_count_changed()
signal wordlist_changed()
signal appearance_changed(skin: TrayThemeLibrary.DiceSkin, theme: TrayThemeLibrary.TrayTheme)
signal clipboard_clear_changed(seconds: int)
signal about_requested()
signal close_requested()

var _config: PassphraseConfig
var _syncing: bool = false

var _wordlist_opt: OptionButton
var _word_count_slider: HSlider
var _word_count_value: Label
var _caps_opt: OptionButton
var _letter_caps_row: HBoxContainer
var _letter_caps_spin: SpinBox
var _number_check: CheckButton
var _number_digits_spin: SpinBox
var _number_pos_opt: OptionButton
var _separator_opt: OptionButton
var _skin_opt: OptionButton
var _theme_opt: OptionButton
var _clipboard_opt: OptionButton

const _CLIPBOARD_OPTIONS := [0, 15, 30, 60]


func _ready() -> void:
	custom_minimum_size = Vector2(370, 0)
	_apply_panel_style()
	_build_ui()


func bind_state(
	config: PassphraseConfig,
	skin: TrayThemeLibrary.DiceSkin,
	theme: TrayThemeLibrary.TrayTheme,
	clipboard_seconds: int
) -> void:
	_config = config
	sync_from_state(skin, theme, clipboard_seconds)


func sync_from_state(
	skin: TrayThemeLibrary.DiceSkin,
	theme: TrayThemeLibrary.TrayTheme,
	clipboard_seconds: int
) -> void:
	if _config == null or _wordlist_opt == null:
		return
	_syncing = true

	_wordlist_opt.select(int(_config.wordlist))
	_word_count_slider.value = _config.get_clamped_word_count()
	_word_count_value.text = "%d words" % _config.get_clamped_word_count()
	_caps_opt.select(int(_config.capitalization))
	_letter_caps_spin.value = _config.random_letter_caps_count
	_letter_caps_row.visible = (_config.capitalization == PassphraseConfig.CapitalizationMode.RANDOM_LETTERS)

	_number_check.button_pressed = _config.include_number_group
	_number_digits_spin.value = _config.get_clamped_number_digits()
	_number_pos_opt.select(int(_config.number_position))
	_separator_opt.select(int(_config.separator))

	_skin_opt.select(int(skin))
	_theme_opt.select(int(theme))

	var clip_idx := _CLIPBOARD_OPTIONS.find(clipboard_seconds)
	_clipboard_opt.select(clip_idx if clip_idx >= 0 else 2)

	_syncing = false


func _apply_panel_style() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.095, 0.94)
	style.border_width_left = 1
	style.border_color = Color(0.28, 0.26, 0.24, 0.7)
	style.corner_radius_top_left = 14
	style.corner_radius_bottom_left = 14
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	add_theme_stylebox_override("panel", style)


func _build_ui() -> void:
	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 12)
	add_child(outer)

	# Header
	var header := HBoxContainer.new()
	outer.add_child(header)

	var title := Label.new()
	title.text = "Settings"
	title.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(32, 32)
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_btn)

	# Scrollable body
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)

	# --- WORDLIST & LENGTH ---
	body.add_child(_section_label("PASSPHRASE"))

	body.add_child(_field_label("EFF Wordlist"))
	_wordlist_opt = _make_option_button()
	_wordlist_opt.tooltip_text = "Large: 7,776 words (5 dice, strongest). Short #1: 3-5 letter words (4 dice). Short #2: memorable words with unique 3-letter prefixes (4 dice)."
	_wordlist_opt.add_item("EFF Large (7,776 · 5 dice)", int(WordlistManager.ListType.LARGE))
	_wordlist_opt.add_item("EFF Short #1 (3–5 letter words)", int(WordlistManager.ListType.SHORT_1))
	_wordlist_opt.add_item("EFF Short #2 (Memorable · unique prefix)", int(WordlistManager.ListType.SHORT_2))
	_wordlist_opt.item_selected.connect(_on_wordlist_selected)
	body.add_child(_wordlist_opt)

	var count_row := HBoxContainer.new()
	body.add_child(count_row)
	var count_lbl := _field_label("Word Count")
	count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_row.add_child(count_lbl)
	_word_count_value = Label.new()
	_word_count_value.text = "6 words"
	count_row.add_child(_word_count_value)

	_word_count_slider = HSlider.new()
	_word_count_slider.min_value = PassphraseConfig.MIN_WORDS
	_word_count_slider.max_value = PassphraseConfig.MAX_WORDS
	_word_count_slider.step = 1
	_word_count_slider.value = 6
	_word_count_slider.value_changed.connect(_on_word_count_changed)
	body.add_child(_word_count_slider)

	body.add_child(HSeparator.new())

	# --- MODIFIERS ---
	body.add_child(_section_label("MODIFIERS (LIVE, NO DICE ROLL)"))

	body.add_child(_field_label("Capitalization"))
	_caps_opt = _make_option_button()
	_caps_opt.tooltip_text = "Random Words & Random Letters use the OS CSPRNG. Deterministic modes add 0 extra entropy."
	_caps_opt.add_item("Lowercase", int(PassphraseConfig.CapitalizationMode.LOWERCASE))
	_caps_opt.add_item("Title Case", int(PassphraseConfig.CapitalizationMode.TITLE_CASE))
	_caps_opt.add_item("ALL CAPS", int(PassphraseConfig.CapitalizationMode.ALL_CAPS))
	_caps_opt.add_item("Random Words", int(PassphraseConfig.CapitalizationMode.RANDOM_WORDS))
	_caps_opt.add_item("Random Letters", int(PassphraseConfig.CapitalizationMode.RANDOM_LETTERS))
	_caps_opt.item_selected.connect(_on_caps_selected)
	body.add_child(_caps_opt)

	_letter_caps_row = HBoxContainer.new()
	_letter_caps_row.visible = false
	body.add_child(_letter_caps_row)
	var lc_lbl := _field_label("Random Capitalized Letters")
	lc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_letter_caps_row.add_child(lc_lbl)
	_letter_caps_spin = SpinBox.new()
	_letter_caps_spin.min_value = 1
	_letter_caps_spin.max_value = 12
	_letter_caps_spin.value = 2
	_letter_caps_spin.value_changed.connect(_on_letter_caps_changed)
	_letter_caps_row.add_child(_letter_caps_spin)

	_number_check = CheckButton.new()
	_number_check.text = "Include Number Group"
	_number_check.toggled.connect(_on_number_toggled)
	body.add_child(_number_check)

	var num_row := HBoxContainer.new()
	num_row.add_theme_constant_override("separation", 8)
	body.add_child(num_row)

	var dig_lbl := _field_label("Digits")
	num_row.add_child(dig_lbl)
	_number_digits_spin = SpinBox.new()
	_number_digits_spin.min_value = PassphraseConfig.MIN_NUMBER_DIGITS
	_number_digits_spin.max_value = PassphraseConfig.MAX_NUMBER_DIGITS
	_number_digits_spin.value = 3
	_number_digits_spin.value_changed.connect(_on_number_digits_changed)
	num_row.add_child(_number_digits_spin)

	_number_pos_opt = _make_option_button()
	_number_pos_opt.add_item("At End", int(PassphraseConfig.NumberPosition.END))
	_number_pos_opt.add_item("At Start", int(PassphraseConfig.NumberPosition.START))
	_number_pos_opt.add_item("Random Slot", int(PassphraseConfig.NumberPosition.RANDOM_SLOT))
	_number_pos_opt.item_selected.connect(_on_number_pos_selected)
	num_row.add_child(_number_pos_opt)

	body.add_child(_field_label("Separator"))
	_separator_opt = _make_option_button()
	_separator_opt.add_item("Hyphen ( - )", int(PassphraseConfig.SeparatorMode.HYPHEN))
	_separator_opt.add_item("Space (   )", int(PassphraseConfig.SeparatorMode.SPACE))
	_separator_opt.add_item("Underscore ( _ )", int(PassphraseConfig.SeparatorMode.UNDERSCORE))
	_separator_opt.add_item("Period ( . )", int(PassphraseConfig.SeparatorMode.PERIOD))
	_separator_opt.add_item("Random Symbol (!@#$...)", int(PassphraseConfig.SeparatorMode.RANDOM_SYMBOL))
	_separator_opt.add_item("None", int(PassphraseConfig.SeparatorMode.NONE))
	_separator_opt.item_selected.connect(_on_separator_selected)
	body.add_child(_separator_opt)

	body.add_child(HSeparator.new())

	# --- APPEARANCE ---
	body.add_child(_section_label("APPEARANCE"))

	body.add_child(_field_label("Dice Material"))
	_skin_opt = _make_option_button()
	for i in range(4):
		_skin_opt.add_item(TrayThemeLibrary.get_dice_skin_name(i as TrayThemeLibrary.DiceSkin), i)
	_skin_opt.item_selected.connect(_on_appearance_selected)
	body.add_child(_skin_opt)

	body.add_child(_field_label("Tray Theme"))
	_theme_opt = _make_option_button()
	for i in range(4):
		_theme_opt.add_item(TrayThemeLibrary.get_tray_theme_name(i as TrayThemeLibrary.TrayTheme), i)
	_theme_opt.item_selected.connect(_on_appearance_selected)
	body.add_child(_theme_opt)

	body.add_child(HSeparator.new())

	# --- SECURITY ---
	body.add_child(_section_label("SECURITY"))

	body.add_child(_field_label("Clipboard Auto-Clear"))
	_clipboard_opt = _make_option_button()
	_clipboard_opt.tooltip_text = "Automatically clears your clipboard after the delay—only if it still holds the passphrase you copied."
	_clipboard_opt.add_item("Off", 0)
	_clipboard_opt.add_item("15 seconds", 15)
	_clipboard_opt.add_item("30 seconds (Recommended)", 30)
	_clipboard_opt.add_item("60 seconds", 60)
	_clipboard_opt.item_selected.connect(_on_clipboard_selected)
	body.add_child(_clipboard_opt)

	# Footer
	var about_btn := Button.new()
	about_btn.text = "About DiceLock & EFF License"
	about_btn.pressed.connect(func() -> void: about_requested.emit())
	outer.add_child(about_btn)


func _make_option_button() -> OptionButton:
	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.clip_text = true
	return opt


func _section_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.modulate = Color(0.86, 0.76, 0.56, 0.95)
	return lbl


func _field_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.modulate = Color(0.84, 0.83, 0.80, 1.0)
	return lbl


func _on_wordlist_selected(idx: int) -> void:
	if _syncing or _config == null:
		return
	_config.wordlist = _wordlist_opt.get_item_id(idx) as WordlistManager.ListType
	wordlist_changed.emit()


func _on_word_count_changed(val: float) -> void:
	var count := int(val)
	_word_count_value.text = "%d words" % count
	if _syncing or _config == null:
		return
	_config.word_count = count
	word_count_changed.emit()


func _on_caps_selected(idx: int) -> void:
	if _syncing or _config == null:
		return
	_config.capitalization = _caps_opt.get_item_id(idx) as PassphraseConfig.CapitalizationMode
	_letter_caps_row.visible = (_config.capitalization == PassphraseConfig.CapitalizationMode.RANDOM_LETTERS)
	modifier_changed.emit(true, false)


func _on_letter_caps_changed(val: float) -> void:
	if _syncing or _config == null:
		return
	_config.random_letter_caps_count = int(val)
	modifier_changed.emit(true, false)


func _on_number_toggled(on: bool) -> void:
	if _syncing or _config == null:
		return
	_config.include_number_group = on
	modifier_changed.emit(false, true)


func _on_number_digits_changed(val: float) -> void:
	if _syncing or _config == null:
		return
	_config.number_digits = int(val)
	if _config.include_number_group:
		modifier_changed.emit(false, true)


func _on_number_pos_selected(idx: int) -> void:
	if _syncing or _config == null:
		return
	_config.number_position = _number_pos_opt.get_item_id(idx) as PassphraseConfig.NumberPosition
	if _config.include_number_group:
		number_position_changed.emit()


func _on_separator_selected(idx: int) -> void:
	if _syncing or _config == null:
		return
	_config.separator = _separator_opt.get_item_id(idx) as PassphraseConfig.SeparatorMode
	modifier_changed.emit(true, true)


func _on_appearance_selected(_idx: int) -> void:
	if _syncing:
		return
	var skin := _skin_opt.get_selected_id() as TrayThemeLibrary.DiceSkin
	var theme := _theme_opt.get_selected_id() as TrayThemeLibrary.TrayTheme
	appearance_changed.emit(skin, theme)


func _on_clipboard_selected(idx: int) -> void:
	if _syncing:
		return
	clipboard_clear_changed.emit(_clipboard_opt.get_item_id(idx))
