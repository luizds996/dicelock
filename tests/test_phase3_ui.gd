extends SceneTree

## Headless verification test for Phase 3: SettingsStore persistence, SettingsDrawer,
## AboutDialog, HelpDialog, and full Main HUD integration.

var _failures: int = 0
var _checks: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true
	print("=== DiceLock Phase 3 UI & Persistence Test Suite ===")
	_test_settings_store_roundtrip()
	_test_settings_drawer_and_about()
	_test_main_scene_full_boot()

	print("")
	if _failures == 0:
		print("PASS: All %d Phase 3 assertions succeeded." % _checks)
		quit(0)
	else:
		printerr("FAIL: %d of %d assertions failed." % [_failures, _checks])
		quit(1)
	return true


func _assert(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("  [FAIL] %s" % message)


func _test_settings_store_roundtrip() -> void:
	print("-> Testing SettingsStore save/load (non-sensitive preferences only)...")
	var tmp_path := "/tmp/dicelock_test_settings.cfg"
	var store := SettingsStore.new()
	var cfg := PassphraseConfig.new()
	cfg.wordlist = WordlistManager.ListType.SHORT_2
	cfg.word_count = 8
	cfg.capitalization = PassphraseConfig.CapitalizationMode.RANDOM_LETTERS
	cfg.random_letter_caps_count = 4
	cfg.include_number_group = true
	cfg.number_digits = 5
	cfg.number_position = PassphraseConfig.NumberPosition.RANDOM_SLOT
	cfg.separator = PassphraseConfig.SeparatorMode.RANDOM_SYMBOL
	store.instant_mode = true
	store.clipboard_clear_seconds = 60
	store.dice_skin = TrayThemeLibrary.DiceSkin.CRIMSON_ENAMEL
	store.tray_theme = TrayThemeLibrary.TrayTheme.MIDNIGHT_SLATE

	var err := store.save_from(cfg, tmp_path)
	_assert(err == OK, "SettingsStore.save_from should return OK (got %d)" % err)

	var loaded_store := SettingsStore.new()
	var loaded_cfg := PassphraseConfig.new()
	var ok := loaded_store.load_into(loaded_cfg, tmp_path)
	_assert(ok, "SettingsStore.load_into should succeed")
	_assert(loaded_cfg.wordlist == WordlistManager.ListType.SHORT_2, "Wordlist should round-trip")
	_assert(loaded_cfg.word_count == 8, "Word count should round-trip")
	_assert(loaded_cfg.capitalization == PassphraseConfig.CapitalizationMode.RANDOM_LETTERS, "Caps mode should round-trip")
	_assert(loaded_cfg.random_letter_caps_count == 4, "Letter caps count should round-trip")
	_assert(loaded_cfg.include_number_group == true, "Include number group should round-trip")
	_assert(loaded_cfg.number_digits == 5, "Number digits should round-trip")
	_assert(loaded_cfg.number_position == PassphraseConfig.NumberPosition.RANDOM_SLOT, "Number position should round-trip")
	_assert(loaded_cfg.separator == PassphraseConfig.SeparatorMode.RANDOM_SYMBOL, "Separator should round-trip")
	_assert(loaded_store.instant_mode == true, "Instant mode should round-trip")
	_assert(loaded_store.clipboard_clear_seconds == 60, "Clipboard seconds should round-trip")
	_assert(loaded_store.dice_skin == TrayThemeLibrary.DiceSkin.CRIMSON_ENAMEL, "Dice skin should round-trip")
	_assert(loaded_store.tray_theme == TrayThemeLibrary.TrayTheme.MIDNIGHT_SLATE, "Tray theme should round-trip")

	DirAccess.remove_absolute(tmp_path)


func _test_settings_drawer_and_about() -> void:
	print("-> Testing SettingsDrawer and AboutDialog instantiation...")
	var drawer := SettingsDrawer.new()
	root.add_child(drawer)
	var cfg := PassphraseConfig.new()
	drawer.bind_state(cfg, TrayThemeLibrary.DiceSkin.IVORY, TrayThemeLibrary.TrayTheme.WALNUT_FELT, 30)
	_assert(drawer._wordlist_opt.item_count == 3, "SettingsDrawer should list all 3 EFF wordlists")
	_assert(drawer._caps_opt.item_count == 5, "SettingsDrawer should list all 5 capitalization modes")
	_assert(drawer._separator_opt.item_count == 6, "SettingsDrawer should list all 6 separator modes")
	drawer.queue_free()

	var about := AboutDialog.new()
	root.add_child(about)
	_assert(about.get_child_count() > 0, "AboutDialog should construct its UI cleanly")
	about.queue_free()


func _test_main_scene_full_boot() -> void:
	print("-> Testing full Main scene boot with Phase 3 HUD...")
	var packed: PackedScene = load("res://scenes/main.tscn")
	_assert(packed != null, "Main scene must load")
	var inst := packed.instantiate()
	root.add_child(inst)
	_assert(inst._current_result != null, "Main should generate an initial passphrase on _ready")
	_assert(inst._settings_drawer != null, "Main should instantiate SettingsDrawer")
	_assert(inst._about_dialog != null, "Main should instantiate AboutDialog")
	_assert(inst._help_dialog != null, "Main should instantiate HelpDialog")
	inst.queue_free()
