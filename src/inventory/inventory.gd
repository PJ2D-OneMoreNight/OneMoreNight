class_name Inventory
extends GridContainer

const ITEMS_PER_INVENTORY: int = 5

@export var map: Map
@export var item_spawner_scene: PackedScene


func populate(item_pool: Array[PackedScene]) -> void:
	if map == null:
		push_error("Inventory: map is not assigned.")
		return
	if item_spawner_scene == null:
		push_error("Inventory: item spawner scene is not assigned.")
		return
	if item_pool.size() > ITEMS_PER_INVENTORY:
		push_error("Inventory: item list cannot contain more than %d scenes." % ITEMS_PER_INVENTORY)
		return

	var candidates: Array[PackedScene] = []
	for item_scene in item_pool:
		if item_scene == null:
			push_error("Inventory: item list contains an empty scene.")
			continue
		if not candidates.has(item_scene):
			candidates.append(item_scene)

	for item_scene in candidates:
		var spawner := item_spawner_scene.instantiate() as ItemSpawner
		if spawner == null:
			push_error("Inventory: item spawner scene is not an ItemSpawner.")
			continue

		spawner.item_scene = item_scene
		spawner.map = map
		add_child(spawner)

func get_item_spawners() -> Array[ItemSpawner]:
	var spawners: Array[ItemSpawner] = []
	for child in get_children():
		if child is ItemSpawner:
			spawners.append(child)
	return spawners

func replace_item(old_spawner: ItemSpawner, replacement_scene: PackedScene) -> ItemSpawner:
	if old_spawner == null or old_spawner.get_parent() != self:
		push_error("Inventory: item to replace is not part of this inventory.")
		return null
	if replacement_scene == null:
		push_error("Inventory: replacement item scene is empty.")
		return null
	if item_spawner_scene == null:
		push_error("Inventory: item spawner scene is not assigned.")
		return null

	var new_spawner := item_spawner_scene.instantiate() as ItemSpawner
	if new_spawner == null:
		push_error("Inventory: item spawner scene is not an ItemSpawner.")
		return null

	new_spawner.item_scene = replacement_scene
	new_spawner.map = map
	var old_index := old_spawner.get_index()
	remove_child(old_spawner)
	old_spawner.queue_free()
	add_child(new_spawner)
	move_child(new_spawner, old_index)
	return new_spawner
