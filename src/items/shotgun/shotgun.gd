class_name Shotgun extends Item

@onready var sprite: Sprite2D = $Sprite2D
@onready var attack_sprite: Sprite2D = $AttackSprite
@onready var attack_area: Area2D = $AttackArea
@onready var body_collision: CollisionShape2D = $Body/CollisionShape2D
@onready var body_collision2: CollisionShape2D = $Body/CollisionShape2D2
@onready var body_collision3: CollisionShape2D = $Body/CollisionShape2D3
@onready var cooldown_timer: Timer = $CooldownTimer
@onready var smoke_particles: GPUParticles2D = $SmokeParticles
@onready var shot_audio: AudioStreamPlayer2D = $ShotAudio

const DAMAGE: float = 80
const BLAST_STRENGTH: float = 10000

var player_parts: Array[PlayerPart]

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
	cooldown_timer.start()
	attack_area.set_deferred("monitoring", true)
	body_collision.set_deferred("disabled", false)
	body_collision2.set_deferred("disabled", false)
	body_collision3.set_deferred("disabled", false)

func _on_deactivate() -> void:
	attack_area.set_deferred("monitoring", false)
	body_collision.set_deferred("disabled", true)
	body_collision2.set_deferred("disabled", true)
	body_collision3.set_deferred("disabled", true)

func make_sprite() -> void:
	attack_area.set_deferred("monitoring", false)
	body_collision.set_deferred("disabled", true)
	body_collision2.set_deferred("disabled", true)
	body_collision3.set_deferred("disabled", true)

func _get_shot_direction() -> Vector2:
	var direction: Vector2 = -sprite.global_transform.y.rotated(PI/2)
	if direction.is_zero_approx():
		return Vector2.UP
	return direction.normalized()

func _play_shot_animation(target_scale: Vector2 = Vector2.ONE*0.4) -> void:
	attack_sprite.scale = Vector2.ZERO
	attack_sprite.show()
	attack_sprite.modulate.a = 1
	
	smoke_particles.restart()
	SFX_PITCH.play_sfx_2d(shot_audio)
	
	var tween: Tween = create_tween()
	tween.tween_property(attack_sprite, "scale", target_scale, 0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.set_parallel()
	tween.tween_property(attack_sprite, "modulate:a", 0, 0.1).set_delay(0.1)

func shoot() -> void:
	_hit_player(DAMAGE, BLAST_STRENGTH)
	cooldown_timer.start()
	lose_durability()
	_play_shot_animation()

## Knocks back and damages the first player part in range, if any.
func _hit_player(damage: float, blast_strength: float, damage_multiplier: float = multiplier) -> void:
	if player_parts.is_empty():
		return
	var player_part: PlayerPart = player_parts[0]
	var player: Player = player_part.player
	player.apply_knockback_direction(player_part, _get_shot_direction(), blast_strength)
	player.take_damage(damage, player_part, damage_multiplier, self)

func _on_attack_area_body_entered(body: Node2D) -> void:
	if not body is PlayerPart or (body as PlayerPart).player == null:
		return
	
	if !player_parts.has(body):
		player_parts.append(body)
	

func _on_attack_area_body_exited(body: Node2D) -> void:
	if not body is PlayerPart:
		return
	
	if player_parts.has(body):
		player_parts.remove_at(player_parts.find(body))
	

func _on_broken() -> void:
	attack_area.set_deferred("monitoring", false)


func _on_cooldown_timer_timeout() -> void:
	if durability > 0:
		shoot()
