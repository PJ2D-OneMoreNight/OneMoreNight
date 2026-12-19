class_name Garlic
extends Item

const KNOCKBACK_SPEED: float = 3000.0
const DAMAGE: float = 30.0

@onready var trigger_area: Area2D = $TriggerArea
@onready var icon: AnimatedSprite2D = $Icon
@onready var explosion: Sprite2D = $Explosion
@onready var explosion_audio: AudioStreamPlayer2D = $ExplosionAudio
var _triggered := false

func _init() -> void:
	grid_shape = [
		[1, 1],
		[1, 1],
	]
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

func make_sprite() -> void:
	scale = Vector2(2, 2)

func _on_body_entered(body: Node2D) -> void:
	if _triggered:
		return
	
	if body is not ItemPart:
		return
	
	var part = body as ItemPart
	if !part.item:
		return

	if part is PlayerPart:
		var player: Player = part.player
		trigger_area.set_deferred("monitoring", false)
		player.apply_knockback_from(part, trigger_area.global_position, KNOCKBACK_SPEED)
		player.take_damage(DAMAGE, part, multiplier, self)
	else:
		var direction: Vector2 = (part.global_position - trigger_area.global_position).normalized()
		if direction.is_zero_approx():
			direction = Vector2.UP
		part.linear_velocity *= 0.1
		part.apply_central_impulse(part.mass * direction * KNOCKBACK_SPEED * part.gravity_scale * 0.2)
	
	_triggered = true
	lose_durability(1, false)

func _on_broken() -> void:
	modulate = Color(1, 1, 1, 1)
	SFX_PITCH.play_sfx_2d(explosion_audio)
	icon.show()
	icon.play(&"explode")
	
	var tween = create_tween()
	tween.set_parallel()
	tween.tween_property(explosion, "scale", Vector2(0.25, 0.25), 0.2)
	tween.tween_property(self, "modulate", Color.TRANSPARENT, 0.2).set_delay(0.1).set_ease(Tween.EASE_IN_OUT)
	tween.set_parallel(false)
	tween.tween_callback(_free_after_explosion)

func _free_after_explosion() -> void:
	queue_free()
