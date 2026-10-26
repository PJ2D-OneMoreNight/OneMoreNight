class_name Garlic
extends Item

const KNOCKBACK_SPEED: float = 4500.0
const DAMAGE: float = 100.0
	
@onready var trigger_area: Area2D = $TriggerArea
@onready var icon: AnimatedSprite2D = $Icon
@onready var explosion: Sprite2D = $Explosion
var _triggered := false

func _init() -> void:
	grid_shape = [
		[1, 1],
		[1, 1],
	]
	durability = 1
	icon_texture = preload("res://assets/items/garlic_bomb/garlic_bomb.png")

func _ready() -> void:
	super._ready()
	icon.play(&"idle")

func _on_activate() -> void:
	if not _triggered:
		trigger_area.set_deferred("monitoring", true)
	explosion.scale = Vector2.ZERO

func _on_deactivate() -> void:
	return

func _on_body_entered(body: Node2D) -> void:
	if _triggered:
		return

	var current: Node = body
	while is_instance_valid(current) and not (current is Player):
		current = current.get_parent()

	var player := current as Player
	var member := body as RigidBody2D
	if player == null or member == null:
		return

	_triggered = true
	trigger_area.set_deferred("monitoring", false)
	player.apply_knockback_from(member, trigger_area.global_position, KNOCKBACK_SPEED)
	lose_durability(1)
	player.take_damage(DAMAGE,member)

func _on_broken() -> void:
	icon.show()
	icon.play(&"explode")
	
	var tween = create_tween()
	tween.set_parallel()
	tween.tween_property(explosion, "scale", Vector2(0.25, 0.25), 0.2)
	tween.tween_property(explosion, "modulate", Color.TRANSPARENT, 0.2)
	tween.set_parallel(false)
	tween.tween_callback(queue_free)
