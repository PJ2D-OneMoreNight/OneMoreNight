class_name PlayerSpawner extends ItemSpawner

var player: Player

func spawn_item() -> Item:
	if is_instance_valid(player):
		return null
	player = null
	
	player = super.spawn_item() as Player
	if player == null:
		return null
	player.deactivate()
	
	return player
