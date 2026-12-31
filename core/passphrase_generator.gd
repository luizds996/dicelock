class_name PassphraseGenerator
extends RefCounted

## Generates EFF Diceware passphrases using unbiased CSPRNG rolls and optional modifiers.

var csprng: CSPRNG
var wordlists: WordlistManager


func _init(p_csprng: CSPRNG = null, p_wordlists: WordlistManager = null) -> void:
	csprng = p_csprng if p_csprng != null else CSPRNG.new()
	wordlists = p_wordlists if p_wordlists != null else WordlistManager.new()


## Generates a fresh passphrase according to `config`.
func generate(config: PassphraseConfig) -> PassphraseResult:
	var result := PassphraseResult.new()
	var count := config.get_clamped_word_count()
	var dice_per_word := wordlists.get_dice_count(config.wordlist)

	for i in range(count):
		var rolls := csprng.roll_dice(dice_per_word)
		var key := WordlistManager.dice_to_key(rolls)
		var word := wordlists.lookup(config.wordlist, key)
		result.entries.append(PassphraseResult.WordEntry.new(word, rolls, key))

	_apply_modifiers_and_assemble(result, config)
	return result


## Re-rolls only a single word at `index` and re-assembles the passphrase.
func reroll_word(result: PassphraseResult, index: int, config: PassphraseConfig) -> PassphraseResult:
	if index < 0 or index >= result.entries.size():
		return result

	var dice_per_word := wordlists.get_dice_count(config.wordlist)
	var rolls := csprng.roll_dice(dice_per_word)
	var key := WordlistManager.dice_to_key(rolls)
	var word := wordlists.lookup(config.wordlist, key)
	result.entries[index] = PassphraseResult.WordEntry.new(word, rolls, key)

	_apply_modifiers_and_assemble(result, config, true, false)
	return result


## Adjusts the number of words in an existing result (appending or trimming)
## without changing existing words or rolling the tray.
func adjust_word_count(result: PassphraseResult, config: PassphraseConfig) -> PassphraseResult:
	if result == null:
		return generate(config)

	var target := config.get_clamped_word_count()
	var dice_per_word := wordlists.get_dice_count(config.wordlist)

	while result.entries.size() < target:
		var rolls := csprng.roll_dice(dice_per_word)
		var key := WordlistManager.dice_to_key(rolls)
		var word := wordlists.lookup(config.wordlist, key)
		result.entries.append(PassphraseResult.WordEntry.new(word, rolls, key))

	while result.entries.size() > target:
		result.entries.pop_back()

	_apply_modifiers_and_assemble(result, config, true, false)
	return result


## Re-applies modifiers (numbers, capitalization, separators) to an existing result
## WITHOUT rolling any new dice or changing the underlying words.
func reapply_modifiers(
	result: PassphraseResult,
	config: PassphraseConfig,
	preserve_existing_number: bool = false,
	preserve_existing_caps: bool = false
) -> PassphraseResult:
	if result == null:
		return null
	_apply_modifiers_and_assemble(result, config, preserve_existing_number, preserve_existing_caps)
	return result


func _apply_modifiers_and_assemble(
	result: PassphraseResult,
	config: PassphraseConfig,
	preserve_existing_number: bool = false,
	preserve_existing_caps: bool = false
) -> void:
	# 1. Reset & apply capitalization unless preserving existing capitalization
	if not preserve_existing_caps:
		for entry in result.entries:
			entry.display_word = entry.raw_word.to_lower()

		match config.capitalization:
			PassphraseConfig.CapitalizationMode.LOWERCASE:
				pass
			PassphraseConfig.CapitalizationMode.TITLE_CASE:
				for entry in result.entries:
					if entry.display_word.length() > 0:
						entry.display_word = entry.display_word.substr(0, 1).to_upper() + entry.display_word.substr(1)
			PassphraseConfig.CapitalizationMode.ALL_CAPS:
				for entry in result.entries:
					entry.display_word = entry.display_word.to_upper()
			PassphraseConfig.CapitalizationMode.RANDOM_WORDS:
				var any_upper := false
				for entry in result.entries:
					if csprng.rand_bool():
						entry.display_word = entry.display_word.substr(0, 1).to_upper() + entry.display_word.substr(1)
						any_upper = true
				# Guarantee at least one capitalized word if the user asked for random caps
				if not any_upper and result.entries.size() > 0:
					var pick := csprng.rand_int(result.entries.size())
					var w := result.entries[pick].display_word
					result.entries[pick].display_word = w.substr(0, 1).to_upper() + w.substr(1)
			PassphraseConfig.CapitalizationMode.RANDOM_LETTERS:
				_apply_random_letter_caps(result, config.random_letter_caps_count)

	# 2. Build token list + optional CSPRNG number group
	var tokens: PackedStringArray = PackedStringArray()
	for entry in result.entries:
		tokens.append(entry.display_word)

	var prev_number := result.number_group
	var prev_slot := result.number_slot_index
	result.number_group = ""
	result.number_slot_index = -1

	if config.include_number_group and tokens.size() > 0:
		var expected_digits := config.get_clamped_number_digits()
		if preserve_existing_number and prev_number.length() == expected_digits:
			result.number_group = prev_number
		else:
			result.number_group = csprng.rand_digit_string(expected_digits)

		match config.number_position:
			PassphraseConfig.NumberPosition.START:
				result.number_slot_index = 0
				tokens.insert(0, result.number_group)
			PassphraseConfig.NumberPosition.END:
				result.number_slot_index = tokens.size()
				tokens.append(result.number_group)
			PassphraseConfig.NumberPosition.RANDOM_SLOT:
				var slot := (
					clampi(prev_slot, 0, tokens.size())
					if preserve_existing_number and prev_slot >= 0
					else csprng.rand_int(tokens.size() + 1)
				)
				result.number_slot_index = slot
				tokens.insert(slot, result.number_group)

	# 4. Join tokens with chosen separator(s)
	result.separators_used.clear()
	var assembled := ""
	var sym_len := PassphraseConfig.RANDOM_SYMBOLS.length()
	for i in range(tokens.size()):
		assembled += tokens[i]
		if i < tokens.size() - 1:
			var sep := ""
			if config.separator == PassphraseConfig.SeparatorMode.RANDOM_SYMBOL:
				sep = PassphraseConfig.RANDOM_SYMBOLS.substr(csprng.rand_int(sym_len), 1)
			else:
				sep = config.get_fixed_separator()
			result.separators_used.append(sep)
			assembled += sep

	result.passphrase = assembled
	result.entropy_bits = EntropyCalculator.calculate_bits(config, result.entries.size())
	result.strength_label = EntropyCalculator.get_strength_label(result.entropy_bits)


func _apply_random_letter_caps(result: PassphraseResult, cap_count: int) -> void:
	# Collect all (entry_idx, char_idx) alphabetic positions across all words
	var positions: Array[Vector2i] = []
	for e_idx in range(result.entries.size()):
		var w := result.entries[e_idx].display_word
		for c_idx in range(w.length()):
			var ch := w.unicode_at(c_idx)
			if ch >= 97 and ch <= 122: # a-z
				positions.append(Vector2i(e_idx, c_idx))

	if positions.is_empty():
		return

	var target := clampi(cap_count, 1, positions.size())
	# Fisher-Yates partial shuffle using CSPRNG
	for i in range(target):
		var swap_idx := i + csprng.rand_int(positions.size() - i)
		var tmp := positions[i]
		positions[i] = positions[swap_idx]
		positions[swap_idx] = tmp

		var pos := positions[i]
		var w := result.entries[pos.x].display_word
		result.entries[pos.x].display_word = (
			w.substr(0, pos.y)
			+ w.substr(pos.y, 1).to_upper()
			+ w.substr(pos.y + 1)
		)
