class_name HoldButton
extends Button
## Button that has to be held down for a while. An outline fills around it meanwhile, following the
## shape of its texture, and goes back to empty when it is released too soon.

## Emitted once the button has been held for [member hold_duration].
signal held

## Seconds the button has to be held.
@export var hold_duration: float = 2.0
@export var outline_color: Color = Color(1, 0.8, 0.45)
@export var outline_width: float = 4.0

## Alpha from which a pixel of the texture is part of the shape.
const SHAPE_ALPHA: float = 0.5
## How much the outline may stray from the exact shape, in pixels. Smooths it.
const SHAPE_TOLERANCE: float = 1.0

## Shape of the texture of the button, in pixels of the texture.
var _texture_shape: PackedVector2Array = []

var _holding: bool = false
var _held_time: float = 0.0


func _ready() -> void:
	button_down.connect(_start_hold)
	button_up.connect(_cancel_hold)
	set_process(false)
	_texture_shape = _get_texture_shape()


func _notification(what: int) -> void:
	# The release never arrives if the button is hidden or the game loses the focus meanwhile.
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_hold()


func _process(delta: float) -> void:
	_held_time += delta
	queue_redraw()
	if _held_time >= hold_duration:
		_cancel_hold()
		held.emit()


func _draw() -> void:
	if not _holding:
		return
	var points := _get_outline_points()
	var length := 0.0
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])

	var remaining := length * clampf(_held_time / hold_duration, 0.0, 1.0)
	var filled := PackedVector2Array([points[0]])
	for i in range(1, points.size()):
		var segment := points[i - 1].distance_to(points[i])
		if segment >= remaining:
			filled.append(points[i - 1].move_toward(points[i], remaining))
			break
		filled.append(points[i])
		remaining -= segment
	draw_polyline(filled, outline_color, outline_width, true)


func _start_hold() -> void:
	_holding = true
	_held_time = 0.0
	set_process(true)


func _cancel_hold() -> void:
	if not _holding:
		return
	_holding = false
	_held_time = 0.0
	set_process(false)
	queue_redraw()


## The border of the button, clockwise from the middle of the top side and back to it.
func _get_outline_points() -> PackedVector2Array:
	var shape := PackedVector2Array()
	var box := get_theme_stylebox("normal") as StyleBoxTexture
	for point in _texture_shape:
		var texture_size := box.texture.get_size()
		shape.append(Vector2(
			_fit_axis(point.x, texture_size.x, size.x, box.texture_margin_left, box.texture_margin_right),
			_fit_axis(point.y, texture_size.y, size.y, box.texture_margin_top, box.texture_margin_bottom)
		))
	if shape.is_empty():
		shape = [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]

	# Cut the side that crosses the middle of the top, to start from there.
	var middle := size.x * 0.5
	var start_index := 0
	var start := Vector2(middle, INF)
	for i in shape.size():
		var from := shape[i]
		var to := shape[(i + 1) % shape.size()]
		if from.x <= middle and to.x > middle:
			var y := remap(middle, from.x, to.x, from.y, to.y)
			if y < start.y:
				start.y = y
				start_index = i + 1
	var points := PackedVector2Array([start])
	for i in shape.size():
		points.append(shape[(start_index + i) % shape.size()])
	points.append(start)
	return points


## The outline of the opaque part of the texture of the button, clockwise. Empty without a texture.
func _get_texture_shape() -> PackedVector2Array:
	var box := get_theme_stylebox("normal") as StyleBoxTexture
	if box == null or box.texture == null:
		return PackedVector2Array()
	var image := box.texture.get_image()
	if image == null:
		return PackedVector2Array()
	if image.is_compressed():
		image.decompress()
	var bitmap := BitMap.new()
	bitmap.create_from_image_alpha(image, SHAPE_ALPHA)
	var shape := PackedVector2Array()
	for polygon in bitmap.opaque_to_polygons(Rect2i(Vector2i.ZERO, image.get_size()), SHAPE_TOLERANCE):
		if polygon.size() > shape.size():
			shape = polygon
	# Godot's "clockwise" is with the Y axis up, the opposite of what is seen on screen.
	if Geometry2D.is_polygon_clockwise(shape):
		shape.reverse()
	return shape


## Where a point of the texture ends up in the button: the margins keep their size, the rest stretches.
func _fit_axis(value: float, from: float, to: float, margin_start: float, margin_end: float) -> float:
	if value <= margin_start:
		return value
	if value >= from - margin_end:
		return to - (from - value)
	return remap(value, margin_start, from - margin_end, margin_start, to - margin_end)
