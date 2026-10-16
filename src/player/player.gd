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
	Engine.time_scale = 0.1

# Infinite durability
func lose_durability(_amount: int = 1) -> int:
	return durability

func _on_activate() -> void:
	set_physics_process(true)
	
	for child in get_children():
		if child is RigidBody2D:
			child.freeze = false

func _on_deactivate() -> void:
	set_physics_process(false)
	
	for child in get_children():
		if child is RigidBody2D:
			child.freeze = true

func apply_knockback_from(
	member: RigidBody2D,
	source_position: Vector2,
	strength: float
) -> void:
	if member == null or member.get_parent() != self:
		push_warning("Knockback target must be a rigid-body member of this player.")
		return

	var direction := member.global_position - source_position
	if direction.is_zero_approx():
		direction = Vector2.UP
	member.apply_central_impulse(direction.normalized() * member.mass * strength)

func _physics_process(_delta: float) -> void:
	if Input.is_action_pressed("ui_left"):
		left_arm_lower.apply_force((Vector2.UP + Vector2.LEFT) * 40000)
	if Input.is_action_pressed("ui_right"):
		right_arm_lower.apply_force((Vector2.UP + Vector2.RIGHT) * 40000)
		
	if Input.is_action_pressed("ui_up"):
		head.apply_force(Vector2.UP * 40000)
		
	if Input.is_action_pressed("ui_down"):
		left_leg_lower.apply_force(Vector2.UP * 40000)
		
	if Input.is_action_just_pressed("ui_accept"):
		body_upper.apply_impulse(Vector2.UP * 40000)
	
	if Input.is_action_just_pressed("ui_cancel"):
		if Engine.time_scale == 1:
			Engine.time_scale = 0.1
		else:
			Engine.time_scale = 1
		
