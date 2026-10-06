extends Node2D

@onready var hud: CanvasLayer = $HUD

var player: Player

func start() -> void:
	hud.hide()
	if player != null:
		player.enable()

func _on_start_button_pressed() -> void:
	start()
	$PlayerSpawner.enabled = false

func _on_player_spawner_spawned_player(pl: Player) -> void:
	player = pl

func _on_player_spawner_dispawned_player() -> void:
	player = null
