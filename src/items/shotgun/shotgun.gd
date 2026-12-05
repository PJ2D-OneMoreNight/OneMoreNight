class_name Shotgun extends Item

@onready var sprite: Sprite2D = $Sprite2D
@onready var attack_sprite: Sprite2D = $AttackSprite
@onready var attack_area: Area2D = $AttackArea
@onready var body_collision: CollisionShape2D = $Body/CollisionShape2D
@onready var cooldown_timer: Timer = $CooldownTimer

const DAMAGE: float = 80
const BLAST_STRENGTH: float = 10000

var ready_to_shoot: bool = false

func _init() -> void:
	grid_shape = [
		[1, 1],
		[1, 1],
		[1, 1],
	]

func _ready() -> void:
	attack_sprite.visible = false
	super._ready()

func _on_activate() -> void:
	ready_to_shoot = true
	attack_area.set_deferred("monitoring", true)
	body_collision.set_deferred("disabled", false)

func _on_deactivate() -> void:
	ready_to_shoot = false
	attack_area.set_deferred("monitoring", false)
	body_collision.set_deferred("disabled", true)

func make_sprite() -> void:
	ready_to_shoot = false
	attack_area.set_deferred("monitoring", false)
	body_collision.set_deferred("disabled", true)

func _get_shot_direction() -> Vector2:
	var direction: Vector2 = -sprite.global_transform.y.rotated(PI/2)
	if direction.is_zero_approx():
		return Vector2.UP
	return direction.normalized()

func _play_shot_animation() -> void:
	attack_sprite.scale = Vector2.ZERO
	attack_sprite.show()
	attack_sprite.modulate.a = 1
	
	var tween: Tween = create_tween()
	tween.tween_property(attack_sprite, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.set_parallel()
	tween.tween_property(attack_sprite, "modulate:a", 0, 0.1).set_delay(0.1)

func _on_attack_area_body_entered(body: Node2D) -> void:
	if !ready_to_shoot or !body is PlayerPart and (body as PlayerPart).player != null:
		return
	
	var player: Player = (body as PlayerPart).player
	player.apply_knockback_direction(body, _get_shot_direction(), BLAST_STRENGTH)
	player.take_damage(DAMAGE, body, multiplier, self)
	ready_to_shoot = false
	cooldown_timer.start()
	lose_durability()
	_play_shot_animation()


func _on_broken() -> void:
	attack_area.set_deferred("monitoring", false)


func _on_cooldown_timer_timeout() -> void:
	ready_to_shoot = true
