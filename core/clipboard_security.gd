class_name ClipboardSecurity
extends Node

## Manages copying passphrases to the OS clipboard and safely auto-clearing
## after a configurable delay (only if the clipboard still holds the copied secret).

signal copied(auto_clear_seconds: int)
signal clipboard_cleared()
signal countdown_updated(seconds_remaining: float)

var auto_clear_seconds: int = 30 # 0 disables auto-clear
var _last_copied: String = ""
var _remaining: float = 0.0
var _active: bool = false


func _process(delta: float) -> void:
	if not _active:
		return
	_remaining -= delta
	if _remaining <= 0.0:
		clear_if_unchanged()
	else:
		countdown_updated.emit(_remaining)


func copy_secret(secret: String) -> void:
	if secret.is_empty():
		return
	DisplayServer.clipboard_set(secret)
	if auto_clear_seconds > 0:
		_last_copied = secret
		_remaining = float(auto_clear_seconds)
		_active = true
	else:
		# Do not retain secret in memory when auto-clear is disabled
		_last_copied = ""
		_remaining = 0.0
		_active = false
	copied.emit(auto_clear_seconds)


func clear_if_unchanged() -> void:
	_active = false
	_remaining = 0.0
	if not _last_copied.is_empty():
		var current := DisplayServer.clipboard_get()
		if current == _last_copied:
			DisplayServer.clipboard_set("")
		_last_copied = ""
	clipboard_cleared.emit()


func _exit_tree() -> void:
	# Wipe in-memory reference on app exit
	_last_copied = ""
	_active = false
