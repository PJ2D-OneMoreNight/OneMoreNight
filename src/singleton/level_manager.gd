extends Node

const LEVEL_SCENES: Array[PackedScene] = [
	preload("res://src/levels/level_1.tscn"),
	preload("res://src/levels/level_2.tscn"),
	preload("res://src/levels/level_3.tscn"),
]
const MAX_RESTARTS_PER_LEVEL: int = 3

## Index in [constant LEVEL_SCENES] of the level being played.
var current_level_index: int = 0
## Index of the level that comes after the current one, or -1 if there is none (the run ends there).
## In an endless run it is picked at random among the other levels, so a level never repeats twice in a row.
var next_level_index: int = 1
## How many levels deep the run is (1 for the first level). Keeps growing during an endless run,
## so the thresholds keep getting harder and players can compete for the furthest level reached.
var current_level_number: int = 1
var restarts_used_this_level: int = 0
## True once the player chose to keep playing after winning. Endless rounds keep jumping to a random
## level (never the one just played) and only end when the player loses.
var is_endless: bool = false
## Base multiplier of each item, saved by LevelMenu before it leaves the scene, so a continued
## run keeps the multipliers it had. Empty means "pick new ones".
var item_base_multipliers: Dictionary = {}
## Rank the last level was finished with, saved by LevelMenu before the win screen so the item swap
## that follows the start of the endless run can show it.
var completed_rank: String = ""
## True right after the endless run starts: LevelMenu plays the transition out of the last level
## (which the win screen interrupted) before loading the next one.
var endless_transition_pending: bool = false


func start_new_run() -> void:
	current_level_index = 0
	current_level_number = 1
	restarts_used_this_level = 0
	is_endless = false
	endless_transition_pending = false
	completed_rank = ""
	item_base_multipliers.clear()
	_pick_next_level()


## Keeps the finished run going as an endless run. The level just won stays current until LevelMenu
## plays the transition to the next one (see [member endless_transition_pending]).
func start_endless_run() -> void:
	is_endless = true
	endless_transition_pending = true
	_pick_next_level()


func consume_level_restart() -> bool:
	if DebugManager.is_infinite_restarts_enabled():
		return true
	if restarts_used_this_level >= MAX_RESTARTS_PER_LEVEL:
		return false
	restarts_used_this_level += 1
	return true


func get_current_scene() -> PackedScene:
	if current_level_index < 0 or current_level_index >= LEVEL_SCENES.size():
		push_error("LevelManager: current level index is out of range.")
		return null
	return LEVEL_SCENES[current_level_index]


## True on the level that ends the run with the win screen. An endless run has no last level.
func is_last_level() -> bool:
	return not is_endless and current_level_index == LEVEL_SCENES.size() - 1


func can_advance_to_next_level() -> bool:
	return next_level_index >= 0 and next_level_index < LEVEL_SCENES.size()


func advance_to_next_level() -> bool:
	if not can_advance_to_next_level():
		push_error("LevelManager: cannot advance past the last level.")
		return false
	current_level_index = next_level_index
	current_level_number += 1
	restarts_used_this_level = 0
	_pick_next_level()
	return true


## Picks [member next_level_index]: the following level in a normal run, or a random level other than
## the current one in an endless run.
func _pick_next_level() -> void:
	if is_endless:
		var options: Array[int] = []
		for index in LEVEL_SCENES.size():
			if index != current_level_index:
				options.append(index)
		next_level_index = options.pick_random() if not options.is_empty() else current_level_index
	elif current_level_index + 1 < LEVEL_SCENES.size():
		next_level_index = current_level_index + 1
	else:
		next_level_index = -1
