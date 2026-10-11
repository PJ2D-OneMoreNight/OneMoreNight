class_name Garlic
extends Item

func _init() -> void:
	grid_shape = [
		[1]
		]
	durability = 1
	icon_texture = preload("res://icon.svg")
	allowed_surfaces = Item.PlacementSurface.WALLS
