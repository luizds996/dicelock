class_name EntropyCalculator
extends RefCounted

## Calculates honest, mathematically grounded Shannon entropy (in bits)
## for EFF Diceware passphrases and their optional CSPRNG modifiers.

const _LN2 := 0.6931471805599453


static func _log2(x: float) -> float:
	if x <= 1.0:
		return 0.0
	return log(x) / _LN2


static func calculate_bits(config: PassphraseConfig, actual_word_count: int = -1) -> float:
	var words := actual_word_count if actual_word_count >= 0 else config.get_clamped_word_count()
	if words <= 0:
		return 0.0

	var list_size := 7776.0 if config.wordlist == WordlistManager.ListType.LARGE else 1296.0
	var bits := float(words) * _log2(list_size)

	# Random word capitalization adds log2(2^N - 1) bits (deterministic modes add 0)
	if config.capitalization == PassphraseConfig.CapitalizationMode.RANDOM_WORDS:
		var states := pow(2.0, float(words)) - 1.0
		bits += _log2(states)

	# Optional CSPRNG number group
	var token_count := words
	if config.include_number_group:
		var digits := config.get_clamped_number_digits()
		bits += float(digits) * _log2(10.0)
		if config.number_position == PassphraseConfig.NumberPosition.RANDOM_SLOT:
			bits += _log2(float(words + 1))
		token_count += 1

	# Optional random symbol separators between tokens
	if config.separator == PassphraseConfig.SeparatorMode.RANDOM_SYMBOL and token_count > 1:
		var sym_count := float(PassphraseConfig.RANDOM_SYMBOLS.length())
		bits += float(token_count - 1) * _log2(sym_count)

	return bits


static func get_strength_label(bits: float) -> String:
	if bits < 40.0:
		return "Weak"
	elif bits < 60.0:
		return "Fair"
	elif bits < 75.0:
		return "Good"
	elif bits < 95.0:
		return "Strong"
	else:
		return "Vault-Grade"
