class_name PlayerPart extends ItemPart

@export var player: Player

func _ready() -> void:
	if item and !player:
		player = item
	if player:
		item = player
	if !player:
		push_warning("PlayerPart: %s does not have a player!" % name)
	super._ready()

func spawn_blood_spatter(cut: bool = false) -> void:
	var visual := _get_random_visual()
	if visual == null:
		return

	var spatter: BloodSpatter = BloodManager.spawn_blood_spatter()
	spatter.randomize_pattern(true, cut)
	visual.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	visual.add_child(spatter)
	spatter.position = _get_random_visual_position(visual)
	spatter.scale = Vector2(
		spatter.scale.x / visual.global_scale.x,
		spatter.scale.y / visual.global_scale.y
	)

func _get_random_visual() -> CanvasItem:
	var visuals: Array[CanvasItem] = []
	for child in get_children():
		if (child is Sprite2D or child is Polygon2D) and child.visible:
			visuals.append(child as CanvasItem)

	if visuals.is_empty():
		return null
	return visuals.pick_random()

func _get_random_visual_position(visual: CanvasItem) -> Vector2:
	if visual is Polygon2D:
		var polygon := (visual as Polygon2D).polygon
		if polygon.is_empty():
			return Vector2.ZERO

		var bounds := Rect2(polygon[0], Vector2.ZERO)
		for point in polygon:
			bounds = bounds.expand(point)

		for _attempt in 10:
			var point := Vector2(
				randf_range(bounds.position.x, bounds.end.x),
				randf_range(bounds.position.y, bounds.end.y)
			)
			if Geometry2D.is_point_in_polygon(point, polygon):
				return point
		return polygon[randi_range(0, polygon.size() - 1)]

	var sprite := visual as Sprite2D
	if sprite.texture == null:
		return Vector2.ZERO
	var size := sprite.region_rect.size if sprite.region_enabled else sprite.texture.get_size()
	var sample_position := Vector2(
		randf_range(-size.x * 0.5, size.x * 0.5),
		randf_range(-size.y * 0.5, size.y * 0.5)
	)
	return sample_position + sprite.offset
