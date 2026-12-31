class_name ItemSpawner extends TextureButton


signal item_spawned(item: Item, scene: PackedScene, spawner: ItemSpawner)

## Space between the right side of the tooltip and the right side of the spawner.
const TOOLTIP_OFFSET: float = 227.355
## The tooltip grows in height if its text needs it.
const TOOLTIP_SIZE: Vector2 = Vector2(217, 219)

## Keeps the tooltip above the tutorials.
@onready var tooltip_layer: CanvasLayer = $TooltipLayer
@onready var item_tooltip: ItemTooltip = $TooltipLayer/ItemTooltip
@onready var multiplier_container: Control = $HBoxContainer
@onready var multiplier_icon: TextureRect = $HBoxContainer/MultiplierIcon
@onready var multiplier_label: Label = $HBoxContainer/MultiplierLabel

@export var item_scene: PackedScene
@export var map: Map
@export var can_place_multiple: bool = true

var single_instance_item: Item
var _outline_material: Material
## Whether the spawner reacts to the player at all (click, hover outline and tooltip). Set by [Inventory].
var enabled: bool = true
## Whether hovering shows the tooltip (while [member enabled]). Set by [Inventory].
var tooltip_enabled: bool = true
## Whether clicking takes an item from the shelf (while [member enabled]). Set by [Inventory].
var spawning_enabled: bool = true

func _ready() -> void:
	item_tooltip.item_scene = item_scene
	item_tooltip.disappear(true)
	item_tooltip.minimum_size_changed.connect(_place_tooltip)
	visibility_changed.connect(_update_tooltip_layer)
	_update_tooltip_layer()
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
	if spawning_enabled:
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
	item.set_orientation(item.default_rotation)
	item_spawned.emit(item, item_scene, self)
	return item

## This is only visual. Sets the multipler shown in the label.
func set_multiplier(mult: float) -> void:
	multiplier_label.text = "%.02f" % mult
	multiplier_label.add_theme_color_override("font_color", get_multiplier_color(mult))
	multiplier_icon.self_modulate = get_multiplier_color(mult)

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
		disabled = not enabled

## Turns the spawner on or off. While off it cannot be clicked and shows no outline or tooltip.
func set_enabled(value: bool) -> void:
	enabled = value
	disabled = not enabled or is_instance_valid(single_instance_item)
	if not enabled:
		_hide_hover_effects()
	elif is_hovered():
		_on_mouse_entered()

## Turns the tooltip on or off, without changing anything else about the spawner.
func set_tooltip_enabled(value: bool) -> void:
	tooltip_enabled = value
	if not tooltip_enabled:
		_hide_tooltip()
	elif enabled and is_hovered():
		_show_tooltip()

func _on_mouse_entered() -> void:
	if not enabled:
		return
	material = _outline_material
	if tooltip_enabled:
		_show_tooltip()

func _on_mouse_exited() -> void:
	_hide_hover_effects()

func _hide_hover_effects() -> void:
	material = null
	_hide_tooltip()

func _show_tooltip() -> void:
	_place_tooltip()
	item_tooltip.appear()

## The tooltip is in its own layer, so it does not follow the spawner by itself.
func _place_tooltip() -> void:
	var rect := get_global_transform_with_canvas() * Rect2(Vector2.ZERO, size)
	item_tooltip.size = TOOLTIP_SIZE
	var top := rect.get_center().y - item_tooltip.size.y * 0.5
	var lowest_top := maxf(0.0, get_viewport_rect().size.y - item_tooltip.size.y)
	item_tooltip.position = Vector2(
		rect.end.x - TOOLTIP_OFFSET - item_tooltip.size.x,
		clampf(top, 0.0, lowest_top)
	)

## Nor does it hide with it.
func _update_tooltip_layer() -> void:
	tooltip_layer.visible = is_visible_in_tree()

func _hide_tooltip() -> void:
	if item_tooltip.visible and item_tooltip.modulate.a > 0.0:
		item_tooltip.disappear()
