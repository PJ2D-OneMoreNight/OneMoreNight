extends Line2D

@export var target: Node2D          # the node that leaves the trail
@export var max_points := 30
@export var min_distance := 2.0

func _ready() -> void:
	clear_points()

func _process(_delta: float) -> void:
	if target == null:
		return

	var pos := to_local(target.global_position)
	var count := get_point_count()

	if count == 0 or get_point_position(count - 1).distance_to(pos) > min_distance:
		add_point(pos)
	elif count > 0:
		remove_point(0)             # shrink the trail when the node stops

	while get_point_count() > max_points:
		remove_point(0)
