class_name SunlightBeam extends Item

const t_dis = preload("res://assets/items/sketches/sunlight_beam_window.png")
const t_en = preload("res://assets/items/sketches/sunlight_beam.png")

func _init() -> void:
	grid_shape = [
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
	]

func _on_activate() -> void:
	$Sprite2D.texture = t_en
	
	var tween: Tween = create_tween()
	tween.tween_property($Sprite2D, "region_rect:size:x", 1000, 1)
	

func _on_deactivate() -> void:
	$Sprite2D.texture = t_dis
	$Sprite2D.region_rect.size.x = 146
