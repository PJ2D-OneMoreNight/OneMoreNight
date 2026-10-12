class_name Garlic
extends Item

const KNOCKBACK_SPEED: float = 6000.0

@onready var trigger_area: Area2D = $TriggerArea
@onready var icon: Sprite2D = $Icon
@onready var explosion: AnimatedSprite2D = $Explosion
var _triggered := false

func _init() -> void:
	grid_shape = [
		[1, 1],
		[1, 1],
	]
	durability = 1
	icon_texture = preload("res://assets/items/garlic_bomb/garlic_bomb.png")

func activate() -> void:
	if not _triggered:
		trigger_area.set_deferred("monitoring", true)

func _on_body_entered(body: Node2D) -> void:
	if _triggered:
		return

	var current: Node = body
	while current != null and not (current is Player):
		current = current.get_parent()

	var player := current as Player
	var member := body as RigidBody2D
	if player == null or member == null:
		return

	_triggered = true
	trigger_area.set_deferred("monitoring", false)
	player.apply_knockback_from(member, trigger_area.global_position, KNOCKBACK_SPEED)
	lose_durability(1)

func _on_broken() -> void:
	var ancestor := get_parent()
	while ancestor != null:
		var map := ancestor as Map
		if map != null:
			map.unregister_item(self)
			break
		ancestor = ancestor.get_parent()

	icon.hide()
	explosion.show()
	explosion.play(&"explode")

func _on_explosion_animation_finished() -> void:
	queue_free()
