extends Node
## Remembers which interactive tutorials the player has already gone through, so each one only
## appears the first time. The settings have a button to see them all again.

const SAVE_PATH: String = "user://tutorials.cfg"
const SAVE_SECTION: String = "seen"
const PROGRESS_SECTION: String = "progress"
const HAS_PLAYED_KEY: String = "has_played"

## First time placing traps in a room.
const PLACEMENT: StringName = &"placement"
## First time a run is started.
const FIRST_START: StringName = &"first_start"
## First time using the last restart of a room.
const LAST_RESTART: StringName = &"last_restart"
## First time in the item swap menu.
const ITEM_SWAP: StringName = &"item_swap"
## First time there is enough blood to buy a bloodied item.
const BLOODIED: StringName = &"bloodied"
## First time winning.
const FIRST_WIN: StringName = &"first_win"

var _config: ConfigFile = ConfigFile.new()


func _ready() -> void:
	var error := _config.load(SAVE_PATH)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_error("TutorialManager: could not load the seen tutorials (error %d)." % error)


func is_seen(tutorial: StringName) -> bool:
	return _config.get_value(SAVE_SECTION, String(tutorial), false) == true


func has_seen_any() -> bool:
	return _config.has_section(SAVE_SECTION)


## Whether the player has ever been in a room. Until then the menus do not mention the tutorials,
## which would spoil the story.
func has_played() -> bool:
	return _config.get_value(PROGRESS_SECTION, HAS_PLAYED_KEY, false) == true


func mark_played() -> void:
	if has_played():
		return
	_config.set_value(PROGRESS_SECTION, HAS_PLAYED_KEY, true)
	_save()


## Forgets every tutorial, so they all appear again the next time they are due.
func reset() -> void:
	if not has_seen_any():
		return
	_config.erase_section(SAVE_SECTION)
	_save()


func mark_seen(tutorial: StringName) -> void:
	if is_seen(tutorial):
		return
	_config.set_value(SAVE_SECTION, String(tutorial), true)
	_save()


func _save() -> void:
	var error := _config.save(SAVE_PATH)
	if error != OK:
		push_error("TutorialManager: could not save the seen tutorials (error %d)." % error)
