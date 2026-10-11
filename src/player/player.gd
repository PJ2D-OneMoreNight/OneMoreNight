class_name Player extends Item

@onready var body_lower: RigidBody2D = $BodyLower
@onready var left_arm_lower: RigidBody2D = $LeftArmLower
@onready var right_arm_lower: RigidBody2D = $RightArmLower
@onready var head: RigidBody2D = $Head
@onready var left_leg_lower: RigidBody2D = $LeftLegLower
@onready var body_upper: RigidBody2D = $BodyUpper

func _init() -> void:
	grid_shape = [
		[1, 1, 1],
		[1, 1, 1],
		[1, 1, 1],
		[1, 1, 1],
		[1, 1, 1],
		[1, 1, 1],
	]

# Infinite durability
func lose_durability(_amount: int = 1) -> int:
	return durability

func enable() -> void:
	set_physics_process(true)
	
	for child in get_children():
		if child is RigidBody2D:
			child.freeze = false

func disable() -> void:
	set_physics_process(false)
	
	for child in get_children():
		if child is RigidBody2D:
			child.freeze = true

func _physics_process(_delta: float) -> void:
	if Input.is_action_pressed("ui_left"):
		left_arm_lower.apply_force(Vector2.LEFT * 20000)
	if Input.is_action_pressed("ui_right"):
		right_arm_lower.apply_force(Vector2.RIGHT * 20000)
		
	if Input.is_action_pressed("ui_up"):
		head.apply_force(Vector2.UP * 20000)
		
	if Input.is_action_pressed("ui_down"):
		left_leg_lower.apply_force(Vector2.UP * 20000)
		
	if Input.is_action_just_pressed("ui_accept"):
		body_upper.apply_impulse(Vector2.UP * 20000)
