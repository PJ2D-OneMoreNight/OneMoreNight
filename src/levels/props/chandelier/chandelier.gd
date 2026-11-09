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

var can_take_hit: bool = false
var _initial_pole_transform: Transform2D
var _initial_lights_transform: Transform2D
var _initial_lights_joint_node_a: NodePath
var _initial_lights_joint_node_b: NodePath
var _initial_durability: int

func _ready() -> void:
	_initial_durability = max_durability
	_initial_pole_transform = pole.transform
	_initial_lights_transform = lights.transform
	_initial_lights_joint_node_a = lights_joint.node_a
	_initial_lights_joint_node_b = lights_joint.node_b
	super._ready()

func _on_activate() -> void:
	lights.freeze = false
	pole.freeze = false
	can_take_hit = true
	lights_sprite.texture = CHANDELIER_SPRITE
	lights_collision.shape = CHANDELIER_LIGHTS_COLLISION_NORMAL

func _on_deactivate() -> void:
	cooldown_timer.stop()
	lights.freeze = true
	pole.freeze = true
	can_take_hit = true
	
	#if durability != _initial_durability:
	#durability = _initial_durability
	#durability_changed.emit(durability)
	
	pole.transform = _initial_pole_transform
	lights.transform = _initial_lights_transform
	pole.linear_velocity = Vector2.ZERO
	pole.angular_velocity = 0.0
	lights.linear_velocity = Vector2.ZERO
	lights.angular_velocity = 0.0
	pole.sleeping = true
	lights.sleeping = true
	#lights_joint.node_a = _initial_lights_joint_node_a
	#lights_joint.node_b = _initial_lights_joint_node_b
	lights_sprite.texture = CHANDELIER_SPRITE
	lights_collision.shape = CHANDELIER_LIGHTS_COLLISION_NORMAL

	for child in lights.get_children():
		if child is PointLight2D:
			(child as PointLight2D).enabled = true

	for child in get_children():
		if child is GPUParticles2D:
			child.queue_free()

func lose_durability(amount: int = 1, _show_bar: bool = true) -> int:
	if !can_take_hit:
		return durability
	var res = super.lose_durability(amount, false)
	can_take_hit = false
	cooldown_timer.start()
	return res

func _on_broken() -> void:
	lights_sprite.texture = CHANDELIER_BROKEN_SPRITE
	lights_collision.shape = CHANDELIER_LIGHTS_COLLISION_BROKEN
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
