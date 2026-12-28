class_name HoldButton
extends Button
## Button that has to be held down for a while. An outline fills around it meanwhile, and goes back
## to empty when it is released too soon.

## Emitted once the button has been held for [member hold_duration].
signal held

## Seconds the button has to be held.
@export var hold_duration: float = 2.0
@export var outline_color: Color = Color(1, 0.8, 0.45)
@export var outline_width: float = 4.0
@export var corner_radius: float = 10.0

const CORNER_POINTS: int = 8

var _holding: bool = false
var _held_time: float = 0.0


func _ready() -> void:
	button_down.connect(_start_hold)
	button_up.connect(_cancel_hold)
	set_process(false)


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


## The border of the button, clockwise from the middle of the top side.
func _get_outline_points() -> PackedVector2Array:
	var radius := minf(corner_radius, minf(size.x, size.y) * 0.5)
	var top_middle := Vector2(size.x * 0.5, 0.0)
	var centers: Array[Vector2] = [
		Vector2(size.x - radius, radius),
		Vector2(size.x - radius, size.y - radius),
		Vector2(radius, size.y - radius),
		Vector2(radius, radius),
	]
	var points := PackedVector2Array([top_middle])
	for corner in centers.size():
		for i in CORNER_POINTS + 1:
			var angle := (corner - 1 + i / float(CORNER_POINTS)) * PI * 0.5
			points.append(centers[corner] + Vector2.from_angle(angle) * radius)
	points.append(top_middle)
	return points
