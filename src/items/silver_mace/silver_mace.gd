class_name SilverMace extends Item

@onready var attack_area: CharacterBody2D = $AttackArea
@onready var sprite: Sprite2D = $AttackArea/Sprite2D

const ROTATION_SPEED: float = 10

func _init() -> void:
	grid_shape = [
		[0, 1, 1, 1, 0],
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
		[0, 1, 1, 1, 0],
	]

func _on_activate() -> void:
	attack_area.rotation = 0
	attack_area.set_deferred("monitoring", true)

func _on_deactivate() -> void:
	attack_area.rotation = 0
	attack_area.set_deferred("monitoring", false)

func _physics_process(delta: float) -> void:
	if active:
		attack_area.rotate(ROTATION_SPEED * delta)
