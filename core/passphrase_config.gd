class_name PassphraseConfig
extends RefCounted

## Configuration options for DiceLock passphrase generation.

enum CapitalizationMode {
	LOWERCASE,
	TITLE_CASE,
	ALL_CAPS,
	RANDOM_WORDS,
	RANDOM_LETTERS,
}

enum SeparatorMode {
	HYPHEN,
	SPACE,
	UNDERSCORE,
	PERIOD,
	RANDOM_SYMBOL,
	NONE,
}

enum NumberPosition {
	END,
	START,
	RANDOM_SLOT,
}

const MIN_WORDS := 3
const MAX_WORDS := 10
const MIN_NUMBER_DIGITS := 1
const MAX_NUMBER_DIGITS := 6
const RANDOM_SYMBOLS := "!@#$%&*+=?"

var wordlist: WordlistManager.ListType = WordlistManager.ListType.LARGE
var word_count: int = 6
var capitalization: CapitalizationMode = CapitalizationMode.LOWERCASE
var random_letter_caps_count: int = 2
var include_number_group: bool = false
var number_digits: int = 3
var number_position: NumberPosition = NumberPosition.END
var separator: SeparatorMode = SeparatorMode.HYPHEN


func get_clamped_word_count() -> int:
	return clampi(word_count, MIN_WORDS, MAX_WORDS)


func get_clamped_number_digits() -> int:
	return clampi(number_digits, MIN_NUMBER_DIGITS, MAX_NUMBER_DIGITS)


func get_fixed_separator() -> String:
	match separator:
		SeparatorMode.HYPHEN:
			return "-"
		SeparatorMode.SPACE:
			return " "
		SeparatorMode.UNDERSCORE:
			return "_"
		SeparatorMode.PERIOD:
			return "."
		SeparatorMode.NONE:
			return ""
		_:
			return "-"
