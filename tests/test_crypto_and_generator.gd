extends SceneTree

## Headless unit test suite for DiceLock's Phase 1 security & passphrase core.
## Run via: godot --headless --path /Users/herads/.gemini/antigravity/scratch/dicelock --script res://tests/test_crypto_and_generator.gd

var _failures: int = 0
var _checks: int = 0


func _init() -> void:
	print("=== DiceLock Phase 1 Core Test Suite ===")
	_test_wordlists()
	_test_csprng_uniformity()
	_test_passphrase_generation()
	_test_modifiers_and_reroll()
	_test_entropy_math()

	print("")
	if _failures == 0:
		print("PASS: All %d assertions succeeded." % _checks)
		quit(0)
	else:
		printerr("FAIL: %d of %d assertions failed." % [_failures, _checks])
		quit(1)


func _assert(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("  [FAIL] %s" % message)


func _test_wordlists() -> void:
	print("-> Testing EFF Wordlists...")
	var wm := WordlistManager.new()

	_assert(wm.get_word_count(WordlistManager.ListType.LARGE) == 7776, "EFF Large list must have 7776 words")
	_assert(wm.get_word_count(WordlistManager.ListType.SHORT_1) == 1296, "EFF Short #1 must have 1296 words")
	_assert(wm.get_word_count(WordlistManager.ListType.SHORT_2) == 1296, "EFF Short #2 must have 1296 words")

	_assert(wm.lookup(WordlistManager.ListType.LARGE, "11111") == "abacus", "EFF Large 11111 should be 'abacus'")
	_assert(wm.lookup(WordlistManager.ListType.LARGE, "66666") == "zoom", "EFF Large 66666 should be 'zoom'")
	_assert(wm.is_valid_key(WordlistManager.ListType.SHORT_1, "1111"), "EFF Short #1 should contain 1111")
	_assert(not wm.is_valid_key(WordlistManager.ListType.LARGE, "12349"), "Invalid dice digit 9 should not exist")


func _test_csprng_uniformity() -> void:
	print("-> Testing CSPRNG d6 distribution (chi-squared over 60,000 rolls)...")
	var rng := CSPRNG.new()
	var counts := [0, 0, 0, 0, 0, 0]
	var total := 60000

	for i in range(total):
		var roll := rng.roll_d6()
		if roll < 1 or roll > 6:
			_assert(false, "d6 roll out of range: %d" % roll)
			return
		counts[roll - 1] += 1

	# Chi-squared test with df = 5 (critical value at p=0.0001 is ~25.7)
	var expected := float(total) / 6.0
	var chi_sq := 0.0
	for c in counts:
		var diff := float(c) - expected
		chi_sq += (diff * diff) / expected

	print("   d6 counts: %s (chi-squared = %.2f)" % [str(counts), chi_sq])
	_assert(chi_sq < 26.0, "d6 distribution chi-squared too high: %.2f" % chi_sq)

	# Verify rand_int bounds
	for i in range(500):
		var v := rng.rand_int(7)
		if v < 0 or v >= 7:
			_assert(false, "rand_int(7) out of bounds: %d" % v)
			return
	_assert(true, "rand_int(7) stayed within [0, 6]")

	rng.clear_buffer()


func _test_passphrase_generation() -> void:
	print("-> Testing default passphrase generation...")
	var gen := PassphraseGenerator.new()
	var cfg := PassphraseConfig.new()
	var res := gen.generate(cfg)

	_assert(res.entries.size() == 6, "Default generation should produce 6 words")
	_assert(res.passphrase.split("-").size() == 6, "Default hyphen separator should produce 6 parts")
	_assert(res.entropy_bits > 77.0 and res.entropy_bits < 78.0, "6 EFF Large words should be ~77.55 bits")
	_assert(res.strength_label == "Strong", "77.55 bits should be rated Strong")

	# Two consecutive generations should differ
	var res2 := gen.generate(cfg)
	_assert(res.passphrase != res2.passphrase, "Two generated passphrases should not collide")

	res.clear()
	_assert(res.passphrase.is_empty() and res.entries.is_empty(), "Result.clear() should wipe memory fields")


func _test_modifiers_and_reroll() -> void:
	print("-> Testing modifiers (number group, random caps, random symbols) & single-word reroll...")
	var gen := PassphraseGenerator.new()
	var cfg := PassphraseConfig.new()
	cfg.word_count = 5
	cfg.include_number_group = true
	cfg.number_digits = 4
	cfg.number_position = PassphraseConfig.NumberPosition.END
	cfg.capitalization = PassphraseConfig.CapitalizationMode.RANDOM_WORDS
	cfg.separator = PassphraseConfig.SeparatorMode.RANDOM_SYMBOL

	var res := gen.generate(cfg)
	_assert(res.entries.size() == 5, "Should generate 5 words")
	_assert(res.number_group.length() == 4, "Number group should be 4 digits")
	_assert(res.passphrase.ends_with(res.number_group), "Number group at END should end passphrase")
	_assert(res.separators_used.size() == 5, "5 words + 1 number group should have 5 separators")

	# Ensure at least one word has an uppercase letter in RANDOM_WORDS mode
	var has_upper := false
	for e in res.entries:
		if e.display_word != e.display_word.to_lower():
			has_upper = true
			break
	_assert(has_upper, "RANDOM_WORDS mode should capitalize at least one word")

	# Test RANDOM_LETTERS mode
	cfg.capitalization = PassphraseConfig.CapitalizationMode.RANDOM_LETTERS
	cfg.random_letter_caps_count = 3
	var res_letters := gen.generate(cfg)
	var upper_count := 0
	for e in res_letters.entries:
		for i in range(e.display_word.length()):
			var code := e.display_word.unicode_at(i)
			if code >= 65 and code <= 90:
				upper_count += 1
	_assert(upper_count == 3, "RANDOM_LETTERS(3) should capitalize exactly 3 letters (got %d)" % upper_count)

	# Test single-word reroll keeps all other words unchanged
	var before_0 := res.entries[0].dice_key
	var before_2 := res.entries[2].dice_key
	var before_4 := res.entries[4].dice_key
	gen.reroll_word(res, 2, cfg)
	_assert(res.entries[0].dice_key == before_0, "Reroll word 2 should not change word 0")
	_assert(res.entries[4].dice_key == before_4, "Reroll word 2 should not change word 4")
	print("   Rerolled word 2: %s -> %s" % [before_2, res.entries[2].dice_key])

	# Test reapply_modifiers toggles numbers and caps independently without rolling new dice
	var mod_cfg := PassphraseConfig.new()
	var mod_res := gen.generate(mod_cfg)
	var orig_keys := PackedStringArray()
	for e in mod_res.entries:
		orig_keys.append(e.dice_key)

	mod_cfg.include_number_group = true
	gen.reapply_modifiers(mod_res, mod_cfg, false, true)
	var added_num := mod_res.number_group
	_assert(added_num.length() == 3, "Toggling numbers on should add 3-digit group")

	mod_cfg.capitalization = PassphraseConfig.CapitalizationMode.RANDOM_WORDS
	gen.reapply_modifiers(mod_res, mod_cfg, true, false)
	_assert(mod_res.number_group == added_num, "Toggling caps should preserve existing number group")

	for i in range(mod_res.entries.size()):
		_assert(mod_res.entries[i].dice_key == orig_keys[i], "Modifier toggles must never re-roll dice")


func _test_entropy_math() -> void:
	print("-> Testing EntropyCalculator math...")
	var cfg := PassphraseConfig.new()
	cfg.wordlist = WordlistManager.ListType.LARGE
	cfg.word_count = 6
	var base := EntropyCalculator.calculate_bits(cfg)
	_assert(absf(base - 77.548875) < 0.01, "6 Large words entropy should be ~77.55 (got %.4f)" % base)

	cfg.include_number_group = true
	cfg.number_digits = 3
	cfg.number_position = PassphraseConfig.NumberPosition.END
	var with_num := EntropyCalculator.calculate_bits(cfg)
	_assert(absf((with_num - base) - 9.96578) < 0.01, "3 random digits should add ~9.97 bits")

	cfg.wordlist = WordlistManager.ListType.SHORT_1
	cfg.include_number_group = false
	cfg.word_count = 7
	var short7 := EntropyCalculator.calculate_bits(cfg)
	_assert(absf(short7 - 72.37895) < 0.01, "7 Short words entropy should be ~72.38 (got %.4f)" % short7)
