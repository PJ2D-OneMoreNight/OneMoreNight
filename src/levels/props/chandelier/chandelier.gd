class_name Chandelier extends Item

const CHANDELIER_SPRITE = preload("res://assets/level/props/chandelier.png")
const CHANDELIER_BROKEN_SPRITE = preload("res://assets/level/props/chandelier_broken.png")

const CHANDELIER_LIGHTS_COLLISION_BROKEN = preload("res://resources/collisions/chandelier_lights_broken.tres")
const CHANDELIER_LIGHTS_COLLISION_NORMAL = preload("res://resources/collisions/chandelier_lights_normal.tres")

const GLASS_PARTICLES = preload("res://src/levels/props/chandelier/glass_particles.tscn")

@onready var pole: RigidBody2D = $Pole
@onready var lights: RigidBody2D = $Lights
@onready var lights_sprite: Sprite2D = $Lights/Sprite2D
@onready var lights_joint: PinJoint2D = $LightsJoint
@onready var lights_collision: CollisionShape2D = $Lights/CollisionShape2D
@onready var cooldown_timer: Timer = $CooldownTimer
@onready var glass_shattering_audio: AudioStreamPlayer2D = $GlassShatteringAudio
@onready var metal_hit_audio: AudioStreamPlayer2D = $MetalHitAudio

var can_take_hit: bool = false

func _on_activate() -> void:
	lights.collision_mask = 3
	lights.freeze = false
	pole.freeze = false
	can_take_hit = true
	lights_sprite.texture = CHANDELIER_SPRITE
	lights_collision.shape = CHANDELIER_LIGHTS_COLLISION_NORMAL

func _on_deactivate() -> void:
	lights.collision_mask = 3
	cooldown_timer.stop()
	lights.freeze = true
	pole.freeze = true
	can_take_hit = true
	lights_sprite.texture = CHANDELIER_SPRITE
	lights_collision.shape = CHANDELIER_LIGHTS_COLLISION_NORMAL

func lose_durability(amount: int = 1, _show_bar: bool = true) -> int:
	if !can_take_hit:
		return durability
	var res = super.lose_durability(amount, false)
	can_take_hit = false
	cooldown_timer.start()
	return res

func _on_broken() -> void:
	SFX_PITCH.play_sfx_2d(glass_shattering_audio)
	lights_sprite.texture = CHANDELIER_BROKEN_SPRITE
	lights_collision.shape = CHANDELIER_LIGHTS_COLLISION_BROKEN
	lights.collision_mask = 7
	lights_joint.node_a = ""
	lights_joint.node_b = ""
	lights.linear_velocity *= 0.1
	
	for child in lights.get_children():
		if child is PointLight2D:
			child.enabled = false
			
			var particles: GPUParticles2D = GLASS_PARTICLES.instantiate()
			add_child(particles)
			particles.global_position = child.global_position
			
			particles.emitting = true
			particles.finished.connect(particles.queue_free)


func _on_cooldown_timer_timeout() -> void:
	can_take_hit = true

func _on_metal_body_entered(_body: Node) -> void:
	if active and not metal_hit_audio.playing:
		SFX_PITCH.play_sfx_2d(metal_hit_audio)
