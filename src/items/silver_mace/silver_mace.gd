class_name SilverMace extends Item

@onready var attack_area_collision: CollisionShape2D = $AttackArea/CollisionShape2D
@onready var attack_area: AnimatableBody2D = $AttackArea
@onready var sprite: Sprite2D = $AttackArea/Sprite2D

const ROTATION_SPEED: float = 10
const DAMAGE: float = 100
const CONTINUOUS_DURABILITY_LOSS: float = 20
var lost_durability: float = 0
const HIT_DURABILITY_LOSS: float = 50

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
	lost_durability = 0
	attack_area_collision.set_deferred("disabled", false)
	attack_area.sync_to_physics = true
	#attack_area.set_deferred("monitoring", true)

func _on_deactivate() -> void:
	attack_area.rotation = 0
	attack_area.sync_to_physics = false
	attack_area_collision.set_deferred("disabled", true)
	#attack_area.set_deferred("monitoring", false)

func _on_broken() -> void:
	attack_area.sync_to_physics = false
	attack_area_collision.set_deferred("disabled", true)

func _physics_process(delta: float) -> void:
	if !active:
		return
	
	if durability <= 0:
		return
	
	attack_area.rotate(ROTATION_SPEED * delta)
	lost_durability += CONTINUOUS_DURABILITY_LOSS * delta
	if lost_durability > 2:
		lose_durability(floor(lost_durability))
		lost_durability = lost_durability - floor(lost_durability)
