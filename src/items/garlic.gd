class_name Garlic
extends "res://src/items/item.gd"

func _init() -> void:
	grid_shape = [
		[1, 1],
		[1, 0]
		]
	durability = 1
	icon_texture = preload("res://icon.svg")
	wall_only = true