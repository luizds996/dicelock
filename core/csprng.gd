class_name CSPRNG
extends RefCounted

## Cryptographically Secure Pseudo-Random Number Generator wrapper for Godot 4.
## Draws exclusively from the OS CSPRNG via Crypto.generate_random_bytes()
## and uses rejection sampling to eliminate modulo bias.

const _BUFFER_SIZE := 64
const _D6_REJECTION_LIMIT := 252 # Largest multiple of 6 <= 256 (6 * 42)
const _U32_MAX_PLUS_ONE := 4294967296 # 2^32

var _crypto: Crypto
var _buffer: PackedByteArray
var _cursor: int = 0


func _init() -> void:
	_crypto = Crypto.new()
	_buffer = PackedByteArray()
	_cursor = 0


func _refill() -> void:
	_buffer = _crypto.generate_random_bytes(_BUFFER_SIZE)
	_cursor = 0
	assert(_buffer.size() == _BUFFER_SIZE, "CSPRNG: OS Crypto.generate_random_bytes() failed to return requested bytes")


## Returns a single cryptographically random byte in [0, 255].
func next_byte() -> int:
	if _cursor >= _buffer.size():
		_refill()
	var value: int = _buffer[_cursor]
	_cursor += 1
	return value


## Returns a cryptographically random unsigned 32-bit integer in [0, 2^32 - 1].
func next_u32() -> int:
	var b0 := next_byte()
	var b1 := next_byte()
	var b2 := next_byte()
	var b3 := next_byte()
	return b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)


## Returns an unbiased random 6-sided die roll in [1, 6] using rejection sampling.
func roll_d6() -> int:
	while true:
		var b := next_byte()
		if b < _D6_REJECTION_LIMIT:
			return (b % 6) + 1
	return 1 # Unreachable


## Rolls `count` independent unbiased d6 dice.
func roll_dice(count: int) -> PackedInt32Array:
	var rolls := PackedInt32Array()
	rolls.resize(max(0, count))
	for i in range(rolls.size()):
		rolls[i] = roll_d6()
	return rolls


## Returns an unbiased random integer in [0, max_exclusive - 1].
func rand_int(max_exclusive: int) -> int:
	if max_exclusive <= 1:
		return 0
	var limit: int = _U32_MAX_PLUS_ONE - (_U32_MAX_PLUS_ONE % max_exclusive)
	while true:
		var value := next_u32()
		if value < limit:
			return value % max_exclusive
	return 0 # Unreachable


## Returns an unbiased random boolean (50/50).
func rand_bool() -> bool:
	return (next_byte() & 1) == 1


## Generates a zero-padded string of `digit_count` independent random digits (0-9).
func rand_digit_string(digit_count: int) -> String:
	var out := ""
	for i in range(max(0, digit_count)):
		out += str(rand_int(10))
	return out


## Overwrites internal random byte buffer in memory.
func clear_buffer() -> void:
	for i in range(_buffer.size()):
		_buffer[i] = 0
	_buffer.clear()
	_cursor = 0
