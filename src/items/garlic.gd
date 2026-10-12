class_name Garlic
extends Item

const KNOCKBACK_SPEED: float = 1000.0

@onready var trigger_area: Area2D = $TriggerArea
var _triggered := false

func _init() -> void:
	grid_shape = [
		[1, 1],
		[1, 1],
	]
	durability = 1
	icon_texture = preload("res://icon.svg")

func _ready() -> void:
	super._ready()
	trigger_area.body_entered.connect(_on_body_entered)
	broken.connect(_on_broken)

func _on_body_entered(body: Node2D) -> void:
	if _triggered:
		return

	var current: Node = body
	while current != null and not (current is Player):
		current = current.get_parent()

	var player := current as Player
	if player == null:
		return

	_triggered = true
	trigger_area.set_deferred("monitoring", false)
	var direction := body.global_position - trigger_area.global_position
	if direction.is_zero_approx():
		direction = Vector2.UP
	direction = direction.normalized()

	for child in player.get_children():
		if child is RigidBody2D:
			var rigid_body := child as RigidBody2D
			rigid_body.apply_central_impulse(direction * rigid_body.mass * KNOCKBACK_SPEED)

	lose_durability(1)

func _on_broken() -> void:
	var map := get_parent() as Map
	if map != null:
		map.remove_item(self)
	else:
		queue_free()