class_name ItemSpawner extends TextureButton

@onready var item_tooltip: ItemTooltip = $ItemTooltip

signal item_spawned(item: Item, scene: PackedScene, spawner: ItemSpawner)

@onready var multiplier_label: Label = $MultiplierLabel

@export var item_scene: PackedScene
@export var map: Map
@export var can_place_multiple: bool = true

var single_instance_item: Item
var _outline_material: Material

func _ready() -> void:
	item_tooltip.item_scene = item_scene
	item_tooltip.disappear(true)
	_outline_material = material
	material = null
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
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

	if is_instance_valid(single_instance_item):
		return null

	var item := item_scene.instantiate() as Item
	if item == null:
		push_error("ItemSpawner: item scene is not an Item type.")
		return null

	if not can_place_multiple:
		single_instance_item = item
		disabled = true
		item.tree_exiting.connect(_on_single_instance_item_exiting.bind(item), CONNECT_ONE_SHOT)

	if map != null:
		map.add_child(item)
	else:
		push_warning("ItemSpawner: no map node, adding item as sibling.")
		add_sibling(item)

	item.deactivate()
	item_spawned.emit(item, item_scene, self)
	return item

## This is only visual. Sets the multipler shown in the label.
func set_multiplier(mult: float) -> void:
	multiplier_label.text = "✖%.02f" % mult
	multiplier_label.add_theme_color_override("font_color", get_multiplier_color(mult))

## Gets the correct color based on the multiplier
func get_multiplier_color(mult: float) -> Color:
	if mult >= 2.0:
		return Color(0.0, 1.0, 0.0, 1.0)
	elif mult >= 1.25:
		return Color(1.0, 1.0, 0.0, 1.0)
	elif mult >= 0.75:
		return Color(1.0, 0.314, 0.0, 1.0)
	else:
		return Color(1.0, 0.0, 0.0, 1.0)

func _on_single_instance_item_exiting(item: Item) -> void:
	if single_instance_item == item:
		single_instance_item = null
		disabled = false

func _on_mouse_entered() -> void:
	material = _outline_material
	item_tooltip.appear()

func _on_mouse_exited() -> void:
	material = null
	item_tooltip.disappear()
