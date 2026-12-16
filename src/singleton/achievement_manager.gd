extends Node
## Tracks the achievements, saves the unlocked ones so they are kept forever,
## and shows a popup when one is unlocked.

signal achievement_unlocked(achievement: Dictionary)

const SAVE_PATH: String = "user://achievements.cfg"
const SAVE_SECTION: String = "unlocked"
const POPUP_SCENE: PackedScene = preload("res://src/ui/achievements/achievement_popup.tscn")
## Previews are rendered at the size the playable level takes on screen.
const LEVEL_PREVIEW_SIZE: Vector2i = Vector2i(1000, 720)
## Draw layer of the popup, above every menu.
const POPUP_LAYER: int = 100

## Every achievement, in the order they are listed. Each one has:
## [br]- [code]id[/code]: unique and never changed, it is what gets saved.
## [br]- [code]title[/code] and [code]description[/code].
## [br]- Optional [code]level_number[/code] and [code]rank[/code]: unlocked by
## reaching that rank (or a higher one) in that level. The card then shows the
## room with the rank in front of it.
## [br]- Optional [code]total_score[/code]: unlocked by reaching that total score in a run.
## [br]- Optional [code]image[/code]: path of a picture to show in the card's box
## instead of a room (for achievements that are not from a level).
## [br]- Optional [code]badge[/code]: text shown in front of the picture when there is no rank.
## [br]- Optional [code]hidden[/code]: when [code]true[/code], the title, description
## and picture are kept secret until the achievement is unlocked.
const ACHIEVEMENTS: Array[Dictionary] = [
	{
		"id": "level_1_rank_a",
		"title": "A Rough Welcome",
		"description": "Reach rank A or higher in the Entrance Hall.",
		"level_number": 1,
		"rank": "A",
	},
	{
		"id": "level_1_rank_s",
		"title": "Grand Entrance",
		"description": "Reach rank S in the Entrance Hall.",
		"level_number": 1,
		"rank": "S",
	},
	{
		"id": "level_2_rank_a",
		"title": "Down in the Dungeon",
		"description": "Reach rank A or higher in the Dungeon.",
		"level_number": 2,
		"rank": "A",
	},
	{
		"id": "level_2_rank_s",
		"title": "Dungeon Master",
		"description": "Reach rank S in the Dungeon.",
		"level_number": 2,
		"rank": "S",
	},
	{
		"id": "level_3_rank_a",
		"title": "Skeletons in the Attic",
		"description": "Reach rank A or higher in the Attic.",
		"level_number": 3,
		"rank": "A",
	},
	{
		"id": "level_3_rank_s",
		"title": "Raising the Roof",
		"description": "Reach rank S in the Attic.",
		"level_number": 3,
		"rank": "S",
	},
	{
		"id": GAME_COMPLETED_ID,
		"title": "One More Night",
		"description": "Complete the game.",
		"image": "res://assets/UI/main_menu.png",
	},
	{
		"id": "total_score_10000",
		"title": "Ultimate Master",
		"description": "Reach a total score of 10000 in a single run.",
		"total_score": 10000.0,
		"image": "res://assets/blood/blood_drop.png",
		"badge": "10K",
	},
	{
		"id": START_ENDLESS_ID,
		"title": "Even Further Beyond",
		"description": "Continue a run after winning it.",
		"image": "res://assets/blood/blood_drop.png",
	},
	{
		"id": SHOT_UNSTABLE_ID,
		"title": "Misfire",
		"description": "See a bloodied shotgun fire an unstable shot.",
		"image": "res://assets/items/bloodied/shotgun.png",
		"hidden": true,
	},
	{
		"id": HIT_BY_UNSTABLE_ID,
		"title": "Point Blank",
		"description": "Get hit by a bloodied shotgun's unstable shot.",
		"image": "res://assets/items/shotgun/shotgun_blast.png",
		"hidden": true,
	},
]

## Id of the achievement unlocked by reaching the win screen.
const GAME_COMPLETED_ID: String = "game_completed"
## Id of the achievement unlocked by starting an endless run.
const START_ENDLESS_ID: String = "start_endless"
## Id of the achievement unlocked by making a bloodied shotgun do an unstable shot.
const SHOT_UNSTABLE_ID: String = "shot_unstable"
## Id of the achievement unlocked by getting hit by a bloodied shotgun's unstable shot.
const HIT_BY_UNSTABLE_ID: String = "hit_by_unstable"

var _unlocked: Dictionary[String, bool] = {}
## Rendered picture of each level, by level number. Created the first time it is needed.
var _level_previews: Dictionary[int, Texture2D] = {}
## The [AchievementPopup] shown when an achievement is unlocked.
var _popup


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()

	var layer := CanvasLayer.new()
	layer.layer = POPUP_LAYER
	add_child(layer)
	_popup = POPUP_SCENE.instantiate()
	layer.add_child(_popup)


## Every achievement, in order (see [constant ACHIEVEMENTS]).
func get_achievements() -> Array[Dictionary]:
	return ACHIEVEMENTS.duplicate(true)


func is_unlocked(achievement_id: String) -> bool:
	return _unlocked.get(achievement_id, false)


func get_unlocked_count() -> int:
	var count := 0
	for achievement in ACHIEVEMENTS:
		if is_unlocked(achievement["id"]):
			count += 1
	return count


## Unlocks the achievement with [param achievement_id], for achievements that
## are not unlocked by a rank (see [method report_rank]).
func unlock(achievement_id: String) -> void:
	for achievement in ACHIEVEMENTS:
		if achievement["id"] == achievement_id:
			_unlock(achievement)
			return
	push_error("AchievementManager: there is no achievement '%s'." % achievement_id)


## Unlocks every achievement of [param level_number] whose rank [param rank]
## reaches (reaching rank S also unlocks rank A).
func report_rank(level_number: int, rank: String) -> void:
	var rank_index := DamageManager.RANKS.find(rank)
	if rank_index < 0:
		return
	for achievement in ACHIEVEMENTS:
		if achievement.get("level_number", -1) != level_number or not achievement.has("rank"):
			continue
		if rank_index >= DamageManager.RANKS.find(achievement["rank"]):
			_unlock(achievement)


## Unlocks every achievement whose total score [param total_score] reaches.
func report_total_score(total_score: float) -> void:
	for achievement in ACHIEVEMENTS:
		if achievement.has("total_score") and total_score >= achievement["total_score"]:
			_unlock(achievement)


## Picture of the level, rendered once into its own isolated 2D world (like the
## previews of [LevelAdvanceMenu]) so it never touches the real level.
func get_level_preview(level_number: int) -> Texture2D:
	if _level_previews.has(level_number):
		return _level_previews[level_number]

	var level_index := level_number - 1
	if level_index < 0 or level_index >= LevelManager.LEVEL_SCENES.size():
		push_error("AchievementManager: there is no level %d." % level_number)
		return null

	var viewport := SubViewport.new()
	viewport.size = LEVEL_PREVIEW_SIZE
	viewport.world_2d = World2D.new()
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

	var level := LevelManager.LEVEL_SCENES[level_index].instantiate()
	# Previews are static: no scripts running and no props that LevelMenu would try to activate.
	level.process_mode = Node.PROCESS_MODE_DISABLED
	_remove_from_props_group(level)
	# Only the room is shown: Eadgyth (the player, part of the map scene) is
	# hidden. It is kept in the scene because the map needs it to place it.
	for node in level.find_children("*", "", true, false):
		if node is Player:
			node.visible = false
	viewport.add_child(level)
	add_child(viewport)

	var texture := viewport.get_texture()
	_level_previews[level_number] = texture
	return texture


func _unlock(achievement: Dictionary) -> void:
	var id: String = achievement["id"]
	if is_unlocked(id):
		return
	_unlocked[id] = true
	_save()

	var unlocked_achievement := achievement.duplicate(true)
	achievement_unlocked.emit(unlocked_achievement)
	# Deferred: ranks are reported from physics callbacks, and the popup may
	# need to build a level preview (instantiating a level) to show it.
	_popup.show_achievement.call_deferred(unlocked_achievement)


func _remove_from_props_group(node: Node) -> void:
	if node.is_in_group("props"):
		node.remove_from_group("props")
	for child in node.get_children():
		_remove_from_props_group(child)


func _load() -> void:
	var config := ConfigFile.new()
	var error := config.load(SAVE_PATH)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_error("AchievementManager: could not load achievements (error %d)." % error)
		return
	if not config.has_section(SAVE_SECTION):
		return
	for id in config.get_section_keys(SAVE_SECTION):
		if config.get_value(SAVE_SECTION, id, false) == true:
			_unlocked[id] = true


func _save() -> void:
	var config := ConfigFile.new()
	for id in _unlocked:
		config.set_value(SAVE_SECTION, id, true)
	var error := config.save(SAVE_PATH)
	if error != OK:
		push_error("AchievementManager: could not save achievements (error %d)." % error)
