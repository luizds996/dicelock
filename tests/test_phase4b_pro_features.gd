extends SceneTree

## Headless verification test for Pro features:
## BatchExporter + BatchRecoveryDialog, 1-10 Dice Sandbox, Quick Presets,
## 2-Mode Main integration (Passphrase & Free Roll), Mini-Tray, and QA regressions.

var _failures: int = 0
var _checks: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true
	print("=== DiceLock Pro Features Test Suite ===")
	_test_batch_exporter()
	_test_ten_dice_sandbox_tray()
	_test_main_modes_and_presets()

	print("")
	if _failures == 0:
		print("PASS: All %d Pro feature assertions succeeded." % _checks)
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


func _test_batch_exporter() -> void:
	print("-> Testing BatchExporter printable HTML recovery card...")
	var gen := PassphraseGenerator.new()
	var cfg := PassphraseConfig.new()
	var batch: Array[PassphraseResult] = []
	for _i in range(5):
		batch.append(gen.generate(cfg))

	var html := BatchExporter.build_printable_html(batch)
	_assert(html.contains("DiceLock Offline Recovery Sheet"), "HTML should include title")
	_assert(html.contains("#5"), "HTML should include 5th row")
	_assert(html.contains("CC BY 3.0 US"), "HTML should include EFF CC-BY attribution")
	_assert(BatchExporter._escape_html("a'b\"c<d>&").contains("&#39;"), "HTML exporter must escape single quotes")

	var tmp_html := "/tmp/dicelock_test_recovery.html"
	var err := BatchExporter.save_html(tmp_html, batch)
	_assert(err == OK and FileAccess.file_exists(tmp_html), "BatchExporter.save_html should write file cleanly")
	DirAccess.remove_absolute(tmp_html)


func _test_ten_dice_sandbox_tray() -> void:
	print("-> Testing 10-dice 2-row Free Roll sandbox layout...")
	var tray := DiceTray.new()
	root.add_child(tray)
	var rng := CSPRNG.new()
	var rolls := rng.roll_dice(10)
	tray.roll_to_values(rolls, true)
	var actual := tray.get_current_top_faces()
	_assert(actual.size() == 10, "Tray should spawn 10 dice")
	_assert(actual == rolls, "All 10 sandbox dice must match CSPRNG faces")
	tray.queue_free()


func _test_main_modes_and_presets() -> void:
	print("-> Testing Main 2-Mode switcher, Quick Presets, Batch dialog, and QA regressions...")
	var packed: PackedScene = load("res://scenes/main.tscn")
	var inst := packed.instantiate()
	root.add_child(inst)

	# Mode switching
	inst._set_app_mode(inst.AppMode.FREE_ROLL)
	_assert(inst._freeroll_section.visible and not inst._passphrase_section.visible, "Free Roll mode should show sandbox section")
	_assert(inst._sandbox_rolls.size() == 5, "Free Roll should roll default 5 dice")

	inst._set_app_mode(inst.AppMode.PASSPHRASE)
	_assert(inst._passphrase_section.visible, "Passphrase mode should show passphrase section")

	# Presets
	inst._apply_preset("vault")
	_assert(inst._config.word_count == 7 and inst._current_result.entries.size() == 7, "Master Vault preset should set 7 Large words")

	inst._apply_preset("strict")
	_assert(inst._config.include_number_group and inst._config.separator == PassphraseConfig.SeparatorMode.RANDOM_SYMBOL, "Strict Website preset should enable numbers + random symbols")

	inst._apply_preset("wifi")
	_assert(inst._config.wordlist == WordlistManager.ListType.SHORT_1 and inst._config.word_count == 3, "Short Wi-Fi preset should use Short #1 with 3 words")

	# Batch dialog
	inst._open_batch_dialog()
	_assert(inst._batch_dialog.visible and inst._batch_dialog._results.size() == 5, "Batch dialog should generate 5 passphrases")
	inst._close_modals()
	_assert(inst._batch_dialog._results.is_empty(), "Closing batch dialog should clear batch secrets from memory")

	# Focus safety & Mini-Tray toggle
	_assert(inst._mini_button.focus_mode == Control.FOCUS_NONE, "Mini button must have FOCUS_NONE so Space never re-triggers it")
	_assert(inst._roll_button.focus_mode == Control.FOCUS_NONE, "Roll button must have FOCUS_NONE")
	_assert(inst._numbers_check.focus_mode == Control.FOCUS_NONE, "Numbers toggle must have FOCUS_NONE")
	_assert(inst._caps_check.focus_mode == Control.FOCUS_NONE, "Caps toggle must have FOCUS_NONE")
	_assert(inst._settings_drawer._word_count_slider.focus_mode == Control.FOCUS_NONE, "Settings sliders must have FOCUS_NONE")

	inst._toggle_mini_mode()
	_assert(inst._mini_mode and inst._mini_button.text == "Full" and not inst._presets_row.visible, "Mini mode should collapse chrome and update label")
	inst._open_batch_dialog()
	_assert(not inst._mini_mode, "Opening a modal while in Mini mode must auto-expand to Full window")
	inst._close_modals()

	# Backup PIN cleared on modifier toggle
	inst._apply_preset("pin")
	_assert(inst._active_pin.length() == 6, "Backup PIN preset should store 6-digit active PIN")
	inst._on_numbers_toggled(true)
	_assert(inst._active_pin.is_empty(), "Toggling modifier after Backup PIN must clear active PIN")

	# Clipboard auto-clear off memory hygiene
	inst._clipboard.auto_clear_seconds = 0
	inst._clipboard.copy_secret("TempSecret123")
	_assert(inst._clipboard._last_copied.is_empty(), "ClipboardSecurity must not retain secret when auto_clear_seconds == 0")

	# Corrupted settings.cfg enum clamping
	var bad_path := "/tmp/dicelock_corrupt_settings.cfg"
	var bad_cfg := ConfigFile.new()
	bad_cfg.set_value("generator", "wordlist", 999)
	bad_cfg.set_value("generator", "capitalization", -50)
	bad_cfg.set_value("generator", "separator", 777)
	bad_cfg.save(bad_path)
	var safe_store := SettingsStore.new()
	var safe_cfg := PassphraseConfig.new()
	safe_store.load_into(safe_cfg, bad_path)
	_assert(int(safe_cfg.wordlist) >= 0 and int(safe_cfg.wordlist) <= 2, "Corrupted wordlist enum must clamp safely")
	_assert(int(safe_cfg.capitalization) >= 0 and int(safe_cfg.capitalization) <= 4, "Corrupted capitalization enum must clamp safely")
	_assert(int(safe_cfg.separator) >= 0 and int(safe_cfg.separator) <= 5, "Corrupted separator enum must clamp safely")
	DirAccess.remove_absolute(bad_path)

	inst.queue_free()
