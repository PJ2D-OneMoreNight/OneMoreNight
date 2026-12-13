class_name Jumper extends Item

@onready var cooldown_timer: Timer = $CooldownTimer
@onready var trigger_area: Area2D = $TriggerArea
@onready var sprite: Sprite2D = $Sprite2D
@onready var jumper_audio: AudioStreamPlayer2D = $JumperAudio
@onready var smoke_particles_left: GPUParticles2D = $SmokeParticlesLeft
@onready var smoke_particles_center: GPUParticles2D = $SmokeParticlesCenter
@onready var smoke_particles_right: GPUParticles2D = $SmokeParticlesRight

const JUMP_FORCE: float = 1000
const PLACED_Y_OFFSET: float = 15.0
var armed: bool = false
@onready var sprite_base_y: float = sprite.position.y

func _init() -> void:
	grid_shape = [
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
	]

func _on_activate() -> void:
	armed = true
	@warning_ignore("narrowing_conversion")
	max_durability *= multiplier
	durability = max_durability
	_create_durability_bar()
	trigger_area.set_deferred("monitoring", true)

func _on_deactivate() -> void:
	armed = false
	trigger_area.set_deferred("monitoring", false)

func _on_trigger_area_body_entered(body: Node2D) -> void:
	if !armed:
		return
	
	if body is not ItemPart:
		return
	
	var part = body as ItemPart
	if !part.item:
		return

	SFX_PITCH.play_sfx_2d(jumper_audio)
	
	if part is PlayerPart: # Player behavior
		var player: Player = part.player
		var direction_side = Vector2(player.get_current_global_position().x - sprite.global_position.x, 0) * 0.003
		var direction = Vector2.UP + direction_side
		direction = direction.normalized()
		player.apply_knockback_direction(part, direction, JUMP_FORCE, 0, true)
		player.register_hit(self)
	else: # Prop behavior
		var direction_side = Vector2(part.global_position.x - sprite.global_position.x, 0) * 0.003
		var direction = Vector2.UP + direction_side
		direction = direction.normalized()
		part.linear_velocity *= 0
		part.apply_central_impulse(part.mass * direction * JUMP_FORCE * part.gravity_scale)
	
	_spawn_smoke_particles()
	lose_durability()
	armed = false
	cooldown_timer.start()
	
	var tween: Tween = create_tween()
	tween.tween_property(sprite, "scale", Vector2(0.25, 0.15), 0.1).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "scale", Vector2(0.2, 0.2), 0.15).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)

func _spawn_smoke_particles() -> void:
	for template in [smoke_particles_left, smoke_particles_center, smoke_particles_right]:
		var particles: GPUParticles2D = template.duplicate()
		add_child(particles)
		particles.finished.connect(particles.queue_free)
		particles.emitting = true

func _on_placed() -> void:
	_set_y_offset(PLACED_Y_OFFSET)

func _on_released() -> void:
	_set_y_offset(0.0)

func _set_y_offset(y_offset: float) -> void:
	sprite.position.y = sprite_base_y + y_offset

func _on_cooldown_timer_timeout() -> void:
	armed = true

func _on_broken() -> void:
	armed = false
	trigger_area.set_deferred("monitoring", false)
