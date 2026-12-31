class_name ItemChangeButton
extends Area2D

@onready var rope: Line2D = $Rope
@onready var collision: CollisionShape2D = $Collision
@onready var item_container: Node2D = $ItemContainer

## Emitted when the user releases the mouse button after dragging.
## The caller is responsible for deciding whether the drop was valid.
signal dropped

const DRAG_FOLLOW_SPEED: float = 12.0
const DRAG_ROTATION_SPEED: float = 10.0
const DRAG_TILT_FACTOR: float = 0.015
const MAX_DRAG_TILT: float = 30.0
## Frame the tutorial puts around the item, from its resting position. The same for every item, whatever
## its shape, with more room below for the ones that hang lower (the mace).
const FRAME: Rect2 = Rect2(-100, -100, 200, 230)

@export var item_scene: PackedScene

## Layer the item moves to while it is away from its place, so it goes over the tutorial. Set by
## [ItemChangeMenu].
var drag_layer: CanvasLayer

var item: Item
var dragging: bool = false
var drag_offset: Vector2 = Vector2.ZERO

## Resting position in the local coordinates of the parent container.
var _resting_position: Vector2 = Vector2.ZERO
## Parent of the button while it is in its place.
var _home: Node

## Fixed global-space position of the rope anchor (computed once on the first _process frame,
## so the parent layout is settled). Stored globally so it stays put as the button is dragged.
var _rope_anchor_global: Vector2
var _rope_anchor_set: bool = false

func _ready() -> void:
	input_pickable = true
	_home = get_parent()

	if item_scene == null:
		push_error("ItemChangeButton: no item scene was assigned.")
		return

	item = item_scene.instantiate() as Item
	if item == null:
		push_error("ItemChangeButton: assigned scene is not an Item.")
		return

	item_container.add_child(item)
	item.deactivate()
	item.hide_placement_outline()
	item.make_sprite()

	var shape_size := item.get_grid_shape_size() * Item.CELL_SIZE * item.scale
	var rectangle := RectangleShape2D.new()
	rectangle.size = shape_size
	collision.shape = rectangle
	# Center the item inside item_container so rotation is around the item's center.
	# shape_size already includes item.scale, and item.position is in the container's space.
	item.position = -shape_size * 0.5
	item_container.position = Vector2.ZERO
	collision.position = Vector2.ZERO

	if _resting_position == Vector2.ZERO:
		_resting_position = position


## Computes the resting position in global screen coordinates dynamically.
## Uses get_global_transform_with_canvas() on the Control parent so the result is
## in the same coordinate space as Node2D.global_position / to_global().
func get_global_resting_position() -> Vector2:
	var parent := _home
	if parent is Control:
		return (parent as Control).get_global_transform_with_canvas() * _resting_position
	elif parent is CanvasItem:
		return (parent as CanvasItem).global_position + _resting_position
	return _resting_position


## Frame around the place where the item hangs on screen, in viewport coordinates. It does not follow
## the item while it swings or is dragged.
func get_frame_rect() -> Rect2:
	return Rect2(get_global_resting_position() + FRAME.position, FRAME.size)


func _process(delta: float) -> void:
	var target_position: Vector2
	var target_rotation := 0.0

	if dragging:
		target_position = get_global_mouse_position() + drag_offset
		z_index = 10
	else:
		target_position = get_global_resting_position()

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
		if not dragging:
			z_index = 0
			_move_to(_home)

	var rotation_weight := 1.0 - exp(-DRAG_ROTATION_SPEED * delta)
	item_container.rotation = lerp_angle(item_container.rotation, deg_to_rad(target_rotation), rotation_weight)
	if absf(item_container.rotation) < 0.001:
		item_container.rotation = 0.0
	_update_rope()


func _input(event: InputEvent) -> void:
	if not dragging:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		dragging = false
		modulate = Color.WHITE
		dropped.emit()

func _update_rope() -> void:
	var item_rope_global := item.to_global(item.rope_point)

	if not _rope_anchor_set:
		_rope_anchor_global = Vector2(item_rope_global.x, -20)
		_rope_anchor_set = true

	var dynamic_point := to_local(item_rope_global)
	var static_point := to_local(_rope_anchor_global)

	rope.points = PackedVector2Array([dynamic_point, static_point])
	

func _on_input_event(
	_viewport: Node,
	event: InputEvent,
	_shape_index: int
) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		dragging = true
		drag_offset = global_position - event.global_position
		# Physics objects cannot change parent in the middle of their own input event.
		_move_to.call_deferred(drag_layer)
		get_viewport().set_input_as_handled()


## Changes the parent of the button without moving it on screen.
func _move_to(new_parent: Node) -> void:
	if new_parent != null and get_parent() != new_parent:
		reparent(new_parent)


func _on_mouse_entered() -> void:
	modulate = Color(1.15, 1.15, 1.15)


func _on_mouse_exited() -> void:
	if not dragging:
		modulate = Color.WHITE
