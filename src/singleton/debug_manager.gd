## Temporary singleton for managing debug mode
extends Node

signal debug_mode_toggled(new_val: bool)

var debug_mode: bool

func toggle_debug_mode() -> bool:
	debug_mode = !debug_mode
	
	debug_mode_toggled.emit(debug_mode)
	
	return debug_mode

func _input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed("DEBUG_TOGGLE"):
		toggle_debug_mode()
