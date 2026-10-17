class_name ItemSpawner extends TextureButton

signal item_spawned(item: Item, scene: PackedScene, spawner: ItemSpawner)

@export var item_scene: PackedScene
@export var map: Map

func _ready() -> void:
	init_button_texture()

## Sets the texture of the button as the icon texture of the item
func init_button_texture() -> void:
	if texture_normal == null and item_scene != null:
		var temp_item := item_scene.instantiate() as Item
		if temp_item != null:
			if temp_item.icon_texture != null:
				texture_normal = temp_item.icon_texture
			temp_item.queue_free()

	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(64, 64)
	ignore_texture_size = true
	stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED

func _on_button_down() -> void:
	spawn_item()

func spawn_item() -> Item:
	if item_scene == null:
		push_warning("ItemSpawner: no item scene.")
		return null

	var item := item_scene.instantiate() as Item
	if item == null:
		push_error("ItemSpawner: item scene is not an Item type.")
		return null
	
	if map != null:
		map.add_child(item)
	else:
		push_warning("ItemSpawner: no map node, adding item as sibling.")
		add_sibling(item)

	item_spawned.emit(item, item_scene, self)
	return item
