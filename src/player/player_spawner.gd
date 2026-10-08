extends Sprite2D

const player_scene: PackedScene = preload("res://src/player/player.tscn")

var enabled: bool = true
var player: Player

signal spawned_player(player: Player)
signal dispawned_player()

func make_player(pos: Vector2) -> Player:
	var new_player: Player = player_scene.instantiate()
	new_player.position = pos
	return new_player

func _input(event: InputEvent) -> void:
	if !enabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if get_rect().has_point(get_local_mouse_position()):
			if player != null:
				get_tree().root.remove_child(player)
				player.queue_free()
				dispawned_player.emit()
			
			var new_player = make_player(position)
			new_player.disable()
			new_player.picked_up = true
			
			get_tree().root.add_child(new_player)
			
			player = new_player
			spawned_player.emit(player)
