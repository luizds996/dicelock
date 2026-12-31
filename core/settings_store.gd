class_name SettingsStore
extends RefCounted

## Persists ONLY non-sensitive UI & generator preferences to user://settings.cfg.
## Generated passphrases, dice rolls, and secrets are NEVER saved to disk.

const SETTINGS_PATH := "user://settings.cfg"

var instant_mode: bool = false
var clipboard_clear_seconds: int = 30
var dice_skin: TrayThemeLibrary.DiceSkin = TrayThemeLibrary.DiceSkin.IVORY
var tray_theme: TrayThemeLibrary.TrayTheme = TrayThemeLibrary.TrayTheme.WALNUT_FELT
var audio_muted: bool = false


func load_into(config: PassphraseConfig, path: String = SETTINGS_PATH) -> bool:
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		return false

	config.wordlist = clampi(
		int(cfg.get_value("generator", "wordlist", int(config.wordlist))),
		0,
		2
	) as WordlistManager.ListType
	config.word_count = clampi(
		int(cfg.get_value("generator", "word_count", config.word_count)),
		PassphraseConfig.MIN_WORDS,
		PassphraseConfig.MAX_WORDS
	)
	config.capitalization = clampi(
		int(cfg.get_value("generator", "capitalization", int(config.capitalization))),
		0,
		4
	) as PassphraseConfig.CapitalizationMode
	config.random_letter_caps_count = clampi(
		int(cfg.get_value("generator", "random_letter_caps_count", config.random_letter_caps_count)),
		1,
		12
	)
	config.include_number_group = bool(cfg.get_value("generator", "include_number_group", config.include_number_group))
	config.number_digits = clampi(
		int(cfg.get_value("generator", "number_digits", config.number_digits)),
		PassphraseConfig.MIN_NUMBER_DIGITS,
		PassphraseConfig.MAX_NUMBER_DIGITS
	)
	config.number_position = clampi(
		int(cfg.get_value("generator", "number_position", int(config.number_position))),
		0,
		2
	) as PassphraseConfig.NumberPosition
	config.separator = clampi(
		int(cfg.get_value("generator", "separator", int(config.separator))),
		0,
		5
	) as PassphraseConfig.SeparatorMode

	instant_mode = bool(cfg.get_value("ui", "instant_mode", instant_mode))
	clipboard_clear_seconds = clampi(int(cfg.get_value("security", "clipboard_clear_seconds", clipboard_clear_seconds)), 0, 300)
	dice_skin = clampi(int(cfg.get_value("appearance", "dice_skin", int(dice_skin))), 0, 3) as TrayThemeLibrary.DiceSkin
	tray_theme = clampi(int(cfg.get_value("appearance", "tray_theme", int(tray_theme))), 0, 3) as TrayThemeLibrary.TrayTheme
	audio_muted = bool(cfg.get_value("audio", "muted", audio_muted))
	return true


func save_from(config: PassphraseConfig, path: String = SETTINGS_PATH) -> int:
	var cfg := ConfigFile.new()
	cfg.set_value("generator", "wordlist", int(config.wordlist))
	cfg.set_value("generator", "word_count", config.get_clamped_word_count())
	cfg.set_value("generator", "capitalization", int(config.capitalization))
	cfg.set_value("generator", "random_letter_caps_count", config.random_letter_caps_count)
	cfg.set_value("generator", "include_number_group", config.include_number_group)
	cfg.set_value("generator", "number_digits", config.get_clamped_number_digits())
	cfg.set_value("generator", "number_position", int(config.number_position))
	cfg.set_value("generator", "separator", int(config.separator))

	cfg.set_value("ui", "instant_mode", instant_mode)
	cfg.set_value("security", "clipboard_clear_seconds", clipboard_clear_seconds)
	cfg.set_value("appearance", "dice_skin", int(dice_skin))
	cfg.set_value("appearance", "tray_theme", int(tray_theme))
	cfg.set_value("audio", "muted", audio_muted)
	return cfg.save(path)
