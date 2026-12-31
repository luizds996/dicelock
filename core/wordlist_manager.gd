class_name WordlistManager
extends RefCounted

## Loads, validates, and indexes the bundled official EFF Diceware wordlists.

enum ListType {
	LARGE,
	SHORT_1,
	SHORT_2,
}

const _LIST_META := {
	ListType.LARGE: {
		"path": "res://data/wordlists/eff_large_wordlist.txt",
		"dice_count": 5,
		"expected_size": 7776,
		"name": "EFF Large (7,776 words · 5 dice)",
	},
	ListType.SHORT_1: {
		"path": "res://data/wordlists/eff_short_wordlist_1.txt",
		"dice_count": 4,
		"expected_size": 1296,
		"name": "EFF Short #1 (1,296 short words · 4 dice)",
	},
	ListType.SHORT_2: {
		"path": "res://data/wordlists/eff_short_wordlist_2_0.txt",
		"dice_count": 4,
		"expected_size": 1296,
		"name": "EFF Short #2 (1,296 memorable · 4 dice)",
	},
}

var _cache: Dictionary = {} # ListType -> Dictionary(String -> String)


func get_dice_count(list_type: ListType) -> int:
	return _LIST_META[list_type]["dice_count"]


func get_word_count(list_type: ListType) -> int:
	var words := _ensure_loaded(list_type)
	return words.size()


func get_expected_word_count(list_type: ListType) -> int:
	return _LIST_META[list_type]["expected_size"]


func get_display_name(list_type: ListType) -> String:
	return _LIST_META[list_type]["name"]


static func dice_to_key(rolls: PackedInt32Array) -> String:
	var key := ""
	for r in rolls:
		key += str(r)
	return key


func is_valid_key(list_type: ListType, dice_key: String) -> bool:
	var words := _ensure_loaded(list_type)
	return words.has(dice_key)


func lookup(list_type: ListType, dice_key: String) -> String:
	var words := _ensure_loaded(list_type)
	return words.get(dice_key, "")


func _ensure_loaded(list_type: ListType) -> Dictionary:
	if _cache.has(list_type):
		return _cache[list_type]

	var path: String = _LIST_META[list_type]["path"]
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("WordlistManager: Failed to open wordlist at %s (err=%d)" % [path, FileAccess.get_open_error()])
		return {}

	var map: Dictionary = {}
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.is_empty():
			continue
		var parts := line.split("\t", false)
		if parts.size() < 2:
			parts = line.split(" ", false)
		if parts.size() >= 2:
			map[parts[0].strip_edges()] = parts[1].strip_edges()

	file.close()
	_cache[list_type] = map
	return map
