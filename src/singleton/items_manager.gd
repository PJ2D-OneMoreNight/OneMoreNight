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

## Blood it costs to turn an item into its bloodied version. Going back to normal is free.
const BLOODIED_SWAP_COST: int = 1000

## Normal item scene path -> its bloodied version.
const BLOODIED_VERSIONS: Dictionary[String, String] = {
	"res://src/items/garlic/garlic.tscn": "res://src/items/bloodied/garlic/bloodied_garlic.tscn",
	"res://src/items/spikes/spikes.tscn": "res://src/items/bloodied/spikes/bloodied_spikes.tscn",
	"res://src/items/jumper/jumper.tscn": "res://src/items/bloodied/jumper/bloodied_jumper.tscn",
	"res://src/items/silver_mace/silver_mace.tscn": "res://src/items/bloodied/silver_mace/bloodied_silver_mace.tscn",
	"res://src/items/crucifix/crucifix.tscn": "res://src/items/bloodied/crucifix/bloodied_crucifix.tscn",
	"res://src/items/holy_sprinkler/holy_sprinkler.tscn": "res://src/items/bloodied/holy_sprinkler/bloodied_holy_sprinkler.tscn",
}


func is_bloodied(item_scene: PackedScene) -> bool:
	return item_scene != null and BLOODIED_VERSIONS.values().has(item_scene.resource_path)


## The bloodied version of [param item_scene], or null if it has none (or is already bloodied).
func get_bloodied_version(item_scene: PackedScene) -> PackedScene:
	if item_scene == null or not BLOODIED_VERSIONS.has(item_scene.resource_path):
		return null
	return load(BLOODIED_VERSIONS[item_scene.resource_path]) as PackedScene


## The normal version of [param item_scene], or null if it is not a bloodied item.
func get_normal_version(item_scene: PackedScene) -> PackedScene:
	if item_scene == null:
		return null
	var normal_path: String = BLOODIED_VERSIONS.find_key(item_scene.resource_path) if is_bloodied(item_scene) else ""
	return load(normal_path) as PackedScene if not normal_path.is_empty() else null


## The other version of [param item_scene] (normal <-> bloodied), or null if there is none.
func get_toggled_version(item_scene: PackedScene) -> PackedScene:
	return get_normal_version(item_scene) if is_bloodied(item_scene) else get_bloodied_version(item_scene)


## Turns the item in inventory slot [param index] into its other version (normal <-> bloodied).
## Turning it bloodied costs [constant BLOODIED_SWAP_COST] blood; going back is free.
## Returns the new scene, or null if it could not be swapped.
func toggle_bloodied(index: int) -> PackedScene:
	if index < 0 or index >= item_scenes.size():
		push_error("ItemsManager: no item in inventory slot %d." % index)
		return null
	var current := item_scenes[index]
	var replacement := get_toggled_version(current)
	if replacement == null:
		return null
	if not is_bloodied(current) and not DamageManager.spend_blood(BLOODIED_SWAP_COST):
		return null
	item_scenes[index] = replacement
	return replacement


func randomize_inventory(size: int = INVENTORY_DEFAULT_SIZE) -> void:
	item_scenes = get_random_item_scenes([], size)

## Returns an array of [param amount] item scenes, excluding the scenes in [param excluded_scenes].
func get_random_item_scenes(excluded_scenes: Array[PackedScene], amount: int) -> Array[PackedScene]:
	if amount < 0:
		push_error("ItemsManager: random item count cannot be negative.")
		return []

	# An owned bloodied item also excludes its normal version.
	excluded_scenes = excluded_scenes.duplicate()
	for excluded in excluded_scenes.duplicate():
		var normal := get_normal_version(excluded)
		if normal != null:
			excluded_scenes.append(normal)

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
