class_name Spikes
extends "res://src/items/item.gd"

func _init() -> void:
	grid_shape = [[1, 1]]
	icon_texture = preload("res://icon.svg")
	wall_only = false