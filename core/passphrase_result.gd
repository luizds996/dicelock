class_name PassphraseResult
extends RefCounted

## Structured output of a passphrase generation.


class WordEntry extends RefCounted:
	var raw_word: String = ""
	var display_word: String = ""
	var dice_rolls: PackedInt32Array = PackedInt32Array()
	var dice_key: String = ""

	func _init(p_raw: String = "", p_rolls: PackedInt32Array = PackedInt32Array(), p_key: String = "") -> void:
		raw_word = p_raw
		display_word = p_raw
		dice_rolls = p_rolls
		dice_key = p_key


var entries: Array[WordEntry] = []
var number_group: String = ""
var number_slot_index: int = -1 # Index in token sequence where number_group was placed
var separators_used: PackedStringArray = PackedStringArray()
var passphrase: String = ""
var entropy_bits: float = 0.0
var strength_label: String = ""


## Clears sensitive strings from memory.
func clear() -> void:
	for entry in entries:
		entry.raw_word = ""
		entry.display_word = ""
		entry.dice_key = ""
		entry.dice_rolls.clear()
	entries.clear()
	number_group = ""
	number_slot_index = -1
	separators_used.clear()
	passphrase = ""
	entropy_bits = 0.0
	strength_label = ""
