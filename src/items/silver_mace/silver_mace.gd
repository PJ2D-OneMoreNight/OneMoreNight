class_name SilverMace extends Item

@onready var attack_area_collision: CollisionShape2D = $DamageBody/CollisionShape2D
@onready var gravity_area: Area2D = $DamageBody/GravityArea ## The area that affects the player's gravity
@onready var damage_area: Area2D = $DamageBody/DamageArea ## The area that deals damage to the player
@onready var damage_body: AnimatableBody2D = $DamageBody ## The body that rotates and makes collision with the player
@onready var sprite: Sprite2D = $DamageBody/Sprite2D
@onready var cooldown_timer: Timer = $CooldownTimer
@onready var hit_audio: AudioStreamPlayer2D = $HitAudio

const ROTATION_SPEED: float = 10
const CONTINUOUS_DURABILITY_LOSS: float = 20
const DAMAGE: float = 40
const HIT_DURABILITY_LOSS: int = 100
var lost_durability: float = 0
var can_do_damage: float = false

func _init() -> void:
	grid_shape = [
		[0, 1, 1, 1, 0],
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
		[0, 1, 1, 1, 0],
	]

func _on_activate() -> void:
	damage_body.rotation = 0
	lost_durability = 0
	can_do_damage = true
	damage_body.sync_to_physics = true
	attack_area_collision.set_deferred("disabled", false)
	gravity_area.set_deferred("monitoring", true)
	gravity_area.gravity_space_override = Area2D.SPACE_OVERRIDE_REPLACE

func _on_deactivate() -> void:
	damage_body.rotation = 0
	lost_durability = 0
	can_do_damage = false
	#damage_body.sync_to_physics = false
	attack_area_collision.set_deferred("disabled", true)
	gravity_area.set_deferred("monitoring", false)
	gravity_area.gravity_space_override = Area2D.SPACE_OVERRIDE_DISABLED

func make_sprite() -> void:
	scale = Vector2(1.5, 1.5)

func _on_broken() -> void:
	#damage_body.sync_to_physics = false
	can_do_damage = false
	damage_area.set_deferred("monitoring", false)
	attack_area_collision.set_deferred("disabled", true)
	gravity_area.set_deferred("monitoring", false)
	gravity_area.gravity_space_override = Area2D.SPACE_OVERRIDE_DISABLED
	
	damage_body.rotation_degrees = int(damage_body.rotation_degrees) % 360
	var tween: Tween = create_tween()
	tween.tween_property(damage_body, "rotation_degrees", 0, 1).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _physics_process(delta: float) -> void:
	if !active:
		return
	
	if durability <= 0:
		return
	
	damage_body.rotate(ROTATION_SPEED * delta)
	lost_durability += CONTINUOUS_DURABILITY_LOSS * delta
	if lost_durability > 2:
		lose_durability(floor(lost_durability))
		lost_durability = lost_durability - floor(lost_durability)


func _on_damage_area_body_entered(body: Node2D) -> void:
	if !can_do_damage: 
		return
	
	if !body is PlayerPart:
		return
	
	var part: PlayerPart = body as PlayerPart
	if !part.player:
		return
	
	var player: Player = part.player
	
	SFX_PITCH.play_sfx_2d(hit_audio)
	player.take_damage(DAMAGE, part, multiplier, self)
	lose_durability(HIT_DURABILITY_LOSS)
	can_do_damage = false
	cooldown_timer.start()

func _on_cooldown_timer_timeout() -> void:
	can_do_damage = active and durability > 0
