class_name PlayerSpawner extends ItemSpawner

var player: Player

func spawn_item() -> Item:
	if player != null:
		return null
	
	player = super.spawn_item()
	player.disable()
	
	return player
