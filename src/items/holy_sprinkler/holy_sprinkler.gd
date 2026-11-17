class_name HolySprinkler extends Item

func _init() -> void:
	grid_shape = [
		[0, 1, 1, 0],
		[0, 1, 1, 0],
		[1, 1, 1, 1],
		[1, 1, 1, 1],
	]

func _on_activate() -> void:
	pass

func _on_deactivate() -> void:
	pass
