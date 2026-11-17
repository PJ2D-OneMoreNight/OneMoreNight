class_name ItemChangeButton
extends Area2D

## Emitted when the user releases the mouse button after dragging.
## The caller is responsible for deciding whether the drop was valid.
signal dropped

const DRAG_FOLLOW_SPEED: float = 12.0
const DRAG_ROTATION_SPEED: float = 10.0
const DRAG_TILT_FACTOR: float = 0.015
const MAX_DRAG_TILT: float = 30.0

@export var item_scene: PackedScene

@onready var collision: CollisionShape2D = $Collision

var item: Item
var dragging: bool = false
var drag_offset: Vector2 = Vector2.ZERO

## Hack to make it store the resting position coreclty
var first_frame: bool = true

var resting_position: Vector2

func _ready() -> void:
	input_pickable = true

	if item_scene == null:
		push_error("ItemChangeButton: no item scene was assigned.")
		return

	item = item_scene.instantiate() as Item
	if item == null:
		push_error("ItemChangeButton: assigned scene is not an Item.")
		return

	add_child(item)
	item.deactivate()
	item.hide_placement_outline()
	if item.rope_node != null:
		item.rope_node.show()

	var shape_size := item.get_grid_shape_size() * Item.CELL_SIZE
	var rectangle := RectangleShape2D.new()
	rectangle.size = shape_size
	collision.shape = rectangle
	item.position = -shape_size * 0.5
	collision.position = Vector2.ZERO
	

func _process(delta: float) -> void:
	var target_position: Vector2
	var target_rotation := 0.0
	
	if first_frame:
		first_frame = false
		resting_position = global_position
	
	if dragging:
		target_position = get_global_mouse_position() + drag_offset
	else:
		target_position = resting_position
	
	var follow_weight := 1.0 - exp(-DRAG_FOLLOW_SPEED * delta)
	var horizontal_velocity := (target_position.x - global_position.x) / maxf(delta, 0.001)
	target_rotation = clampf(
		horizontal_velocity * DRAG_TILT_FACTOR,
		-MAX_DRAG_TILT,
		MAX_DRAG_TILT
	)
	global_position = global_position.lerp(target_position, follow_weight)
	if global_position.distance_squared_to(target_position) < 1.0:
		global_position = target_position

	var rotation_weight := 1.0 - exp(-DRAG_ROTATION_SPEED * delta)
	rotation = lerp_angle(rotation, deg_to_rad(target_rotation), rotation_weight)


func _input(event: InputEvent) -> void:
	if not dragging:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		dragging = false
		modulate = Color.WHITE
		dropped.emit()


func _on_input_event(
	_viewport: Node,
	event: InputEvent,
	_shape_index: int
) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		dragging = true
		drag_offset = global_position - event.global_position
		get_viewport().set_input_as_handled()


func _on_mouse_entered() -> void:
	modulate = Color(1.15, 1.15, 1.15)


func _on_mouse_exited() -> void:
	if not dragging:
		modulate = Color.WHITE
