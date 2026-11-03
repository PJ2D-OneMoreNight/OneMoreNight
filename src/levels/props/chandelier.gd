class_name Chandelier extends Item


@onready var pole: RigidBody2D = $Pole
@onready var lights: RigidBody2D = $Lights

func _on_activate() -> void:
	lights.freeze = false
	pole.freeze = false

func _on_deactivate() -> void:
	lights.freeze = true
	pole.freeze = true
