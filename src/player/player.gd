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

## Returns the current global position of the player, calculated as the mean point between all body parts
func get_current_global_position() -> Vector2:
	var pos: Vector2 = Vector2.ZERO
	var n_parts: int = 0
	
	for child in get_children():
		if child is RigidBody2D:
			n_parts += 1
			pos += child.global_position
	
	if n_parts != 0:
		pos = pos / n_parts
	
	return pos

func apply_knockback_from(
	member: RigidBody2D,
	source_position: Vector2,
	strength: float,
	velocity_factor: float = 0.1
) -> void:
	if member == null or member.get_parent() != self:
		push_warning("Knockback target must be a rigid-body member of this player.")
		return
	
	# Defer so we don't touch bodies in the middle of a physics callback
	_do_knockback.call_deferred(member, source_position, strength, velocity_factor)

func _do_knockback(member: RigidBody2D, source_position: Vector2, strength: float, velocity_factor: float = 0.1) -> void:
	for child in get_children():
		if child is RigidBody2D:
			child.linear_velocity *= velocity_factor
			
			var direction: Vector2 = member.global_position - source_position
			
			if direction.is_zero_approx():
				direction = Vector2.UP
			var velocity: Vector2 = direction.normalized() * strength
			
			if child == member:
				child.apply_central_impulse(child.mass * velocity * 10)
			else:
				child.apply_central_impulse(child.mass * velocity)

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
		
