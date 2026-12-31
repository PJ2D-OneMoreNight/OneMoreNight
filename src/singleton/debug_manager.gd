## Temporary singleton for managing debug mode
extends Node

signal debug_mode_toggled(new_val: bool)
signal free_bloodied_toggled(enabled: bool)

var debug_mode: bool = false
var free_bloodied: bool = false
var infinite_restarts: bool = false

func toggle_debug_mode() -> bool:
	debug_mode = !debug_mode
	
	debug_mode_toggled.emit(debug_mode)
	
	return debug_mode

func set_free_bloodied(enabled: bool) -> void:
	free_bloodied = enabled
	free_bloodied_toggled.emit(enabled)

func is_free_bloodied_enabled() -> bool:
	return debug_mode and free_bloodied

func is_infinite_restarts_enabled() -> bool:
	return debug_mode and infinite_restarts

func _input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed("DEBUG_TOGGLE"):
		toggle_debug_mode()
