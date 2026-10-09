class_name ItemSpanwer extends Sprite2D

var item_scene: PackedScene

func _on_button_down() -> void:
	var item = item_scene.instantiate() as Item
	
	
