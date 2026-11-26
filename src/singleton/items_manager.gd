extends Node

const INVENTORY_DEFAULT_SIZE: int = 4

var item_scenes: Array[PackedScene] = [
	preload("res://src/items/garlic/garlic.tscn"),
	preload("res://src/items/spikes/spikes.tscn"),
	preload("res://src/items/jumper/jumper.tscn"),
	preload("res://src/items/holy_sprinkler/holy_sprinkler.tscn")
]

var item_change_scenes: Array[PackedScene] = [
	preload("res://src/items/garlic/garlic.tscn"),
	preload("res://src/items/spikes/spikes.tscn"),
	preload("res://src/items/jumper/jumper.tscn"),
	preload("res://src/items/silver_mace/silver_mace.tscn"),
	preload("res://src/items/crucifix/crucifix.tscn"),
	preload("res://src/items/holy_sprinkler/holy_sprinkler.tscn"),
	#preload("res://src/items/sunlight_beam/sunlight_beam.tscn") TODO: reinstate
]

func randomize_inventory(size: int = INVENTORY_DEFAULT_SIZE) -> void:
	item_scenes = get_random_item_scenes([], size)

## Returns an array of [param amount] item scenes, excluding the scenes in [param excluded_scenes].
func get_random_item_scenes(excluded_scenes: Array[PackedScene], amount: int) -> Array[PackedScene]:
	if amount < 0:
		push_error("ItemsManager: random item count cannot be negative.")
		return []

	var candidates: Array[PackedScene] = []
	for item_scene in item_change_scenes:
		if item_scene != null and not excluded_scenes.has(item_scene) and not candidates.has(item_scene):
			candidates.append(item_scene)

	if candidates.size() < amount:
		push_error("ItemsManager: not enough available item scenes to choose %d." % amount)
		return []

	candidates.shuffle()
	candidates.resize(amount)
	return candidates
