class_name Chandelier extends Item

@onready var rigid_body_2d: RigidBody2D = $RigidBody2D

func _on_activate() -> void:
	rigid_body_2d.freeze = false

func _on_deactivate() -> void:
	rigid_body_2d.freeze = true
