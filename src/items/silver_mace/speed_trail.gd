class_name SpeedTrail extends Line2D

## The node that leaves the trail.
@export var target: Node2D
## How long (in seconds) each point stays in the trail.
@export var lifetime := 0.15
## Minimum distance the target must move before a new point is added.
@export var min_distance := 2.0
## Only records new points while true. Existing points still fade out when false.
@export var emitting := false:
	set(value):
		if value and not emitting:
			_clear_trail()
		emitting = value

## Age (in seconds) of each point, in the same order a5s the Line2D points.
var _point_ages := PackedFloat32Array()

func _ready() -> void:
	_clear_trail()

func _process(delta: float) -> void:
	_age_points(delta)

	if not emitting or target == null:
		return

	var pos := to_local(target.global_position)
	var count := get_point_count()
	if count == 0 or get_point_position(count - 1).distance_to(pos) > min_distance:
		add_point(pos)
		_point_ages.append(0.0)

## Ages every point and drops the ones older than `lifetime` (oldest are first).
func _age_points(delta: float) -> void:
	for i in _point_ages.size():
		_point_ages[i] += delta
	while not _point_ages.is_empty() and _point_ages[0] > lifetime:
		remove_point(0)
		_point_ages.remove_at(0)

func _clear_trail() -> void:
	clear_points()
	_point_ages.clear()
