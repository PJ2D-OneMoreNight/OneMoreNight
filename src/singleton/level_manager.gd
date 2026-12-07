extends Node

const LEVEL_SCENES: Array[PackedScene] = [
	preload("res://src/levels/level_1.tscn"),
	preload("res://src/levels/level_2.tscn"),
	preload("res://src/levels/level_3.tscn"),
]
const MAX_RESTARTS_PER_LEVEL: int = 3

var current_level_index: int = 0
var restarts_used_this_level: int = 0
## True once the player chose to keep playing after winning. Endless rounds continue from the
## last level instead of ending the run.
var is_endless: bool = false
## Base multiplier of each item, saved by LevelMenu before it leaves the scene, so a continued
## run keeps the multipliers it had. Empty means "pick new ones".
var item_base_multipliers: Dictionary = {}

var current_level_number: int:
	get:
		return current_level_index + 1


func start_new_run() -> void:
	current_level_index = 0
	restarts_used_this_level = 0
	is_endless = false
	item_base_multipliers.clear()


## Keeps the finished run going as an endless run, continuing from the last level.
func start_endless_run() -> void:
	current_level_index = LEVEL_SCENES.size() - 1
	restarts_used_this_level = 0
	is_endless = true


func consume_level_restart() -> bool:
	if restarts_used_this_level >= MAX_RESTARTS_PER_LEVEL:
		return false
	restarts_used_this_level += 1
	return true


func get_current_scene() -> PackedScene:
	if current_level_index < 0 or current_level_index >= LEVEL_SCENES.size():
		push_error("LevelManager: current level index is out of range.")
		return null
	return LEVEL_SCENES[current_level_index]


func is_last_level() -> bool:
	return current_level_index == LEVEL_SCENES.size() - 1


func can_advance_to_next_level() -> bool:
	return current_level_index >= 0 and current_level_index < LEVEL_SCENES.size() - 1


func advance_to_next_level() -> bool:
	if not can_advance_to_next_level():
		push_error("LevelManager: cannot advance past the last level.")
		return false
	current_level_index += 1
	restarts_used_this_level = 0
	return true
