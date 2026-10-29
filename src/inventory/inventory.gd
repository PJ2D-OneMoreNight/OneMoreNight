class_name Inventory
extends GridContainer

## make the limit of items less, this is just all the items, for testing purposes
const ITEMS_PER_LEVEL: int = 7

@export var map: Map
@export var item_spawner_scene: PackedScene


func populate(item_pool: Array[PackedScene]) -> void:
	if map == null:
		push_error("Inventory: map is not assigned.")
		return
	if item_spawner_scene == null:
		push_error("Inventory: item spawner scene is not assigned.")
		return

	var candidates: Array[PackedScene] = []
	for item_scene in item_pool:
		if item_scene == null:
			push_error("Inventory: item list contains an empty scene.")
			continue
		if not candidates.has(item_scene):
			candidates.append(item_scene)

	if candidates.size() < ITEMS_PER_LEVEL:
		push_error("Inventory: item pool must contain at least %d different scenes." % ITEMS_PER_LEVEL)
		return

	candidates.shuffle()
	for item_scene in candidates.slice(0, ITEMS_PER_LEVEL):
		var spawner := item_spawner_scene.instantiate() as ItemSpawner
		if spawner == null:
			push_error("Inventory: item spawner scene is not an ItemSpawner.")
			continue

		spawner.item_scene = item_scene
		spawner.map = map
		add_child(spawner)
