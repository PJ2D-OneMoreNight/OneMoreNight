extends Node2D

@onready var sprite: Sprite2D = $Sprite
@onready var sprite_2: Sprite2D = $Sprite2

const SPEED = 200

func _process(delta: float) -> void:
	if sprite.position.x <= -1192.0:
		sprite.position.x = 679.0
		sprite_2.position.x = 2522.0
	
	sprite.position.x -= delta * SPEED
	sprite_2.position.x -= delta * SPEED
