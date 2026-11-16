extends Node
## Owns the Master bus mute.
##
## On web, audio stays silent until the first user gesture (browser autoplay
## policy). The Master bus is muted while audio is locked OR the player has
## muted the game, so unlocking never overrides the player's own choice.
## Other code must use [member user_muted] instead of muting bus 0 directly.

signal audio_unlocked

const MASTER_BUS: int = 0

## True once audio may play. Always true outside web exports.
var audio_initialized: bool = false

## The player's own mute preference, independent of the autoplay lock.
var user_muted: bool = false:
	set(value):
		user_muted = value
		_apply_mute()


func _ready() -> void:
	audio_initialized = not OS.has_feature("web")
	set_process_input(not audio_initialized)
	_apply_mute()


func _input(event: InputEvent) -> void:
	if audio_initialized or not _is_unlock_gesture(event):
		return
	audio_initialized = true
	set_process_input(false)
	_apply_mute()
	audio_unlocked.emit()


## Mouse, touch, keyboard and gamepad presses all count, so keyboard-only
## and screen-reader players get audio too.
static func _is_unlock_gesture(event: InputEvent) -> bool:
	var is_button: bool = (
		event is InputEventMouseButton
		or event is InputEventScreenTouch
		or event is InputEventKey
		or event is InputEventJoypadButton
	)
	return is_button and event.is_pressed() and not event.is_echo()


func _apply_mute() -> void:
	AudioServer.set_bus_mute(MASTER_BUS, user_muted or not audio_initialized)
