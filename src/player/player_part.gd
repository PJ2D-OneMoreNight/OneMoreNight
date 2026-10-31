class_name PlayerPart extends RigidBody2D

@export var player: Player

func _ready() -> void:
	if !player:
		push_warning("PlayerPart: %s does not have a player!" % name)
	#super._ready()
