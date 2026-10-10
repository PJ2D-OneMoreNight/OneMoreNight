class_name Player extends Item

@onready var body_lower: RigidBody2D = $BodyLower
@onready var left_arm_lower: RigidBody2D = $LeftArmLower
@onready var right_arm_lower: RigidBody2D = $RightArmLower
@onready var head: RigidBody2D = $Head

var picked_up: bool = false

func _init() -> void:
	grid_shape = [
		[1, 1],
		[1, 1],
		[1, 1],
		[1, 1],
		]
	durability = 1
	icon_texture = preload("res://assets/level/map_body.png")
	wall_only = false

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and picked_up:
		global_position = get_global_mouse_position()
	
	if event is InputEventMouseButton and not event.pressed:
		picked_up = false

func enable() -> void:
	set_physics_process(true)
	
	for child in get_children():
		if child is RigidBody2D:
			child.freeze = false
	
	picked_up = false

func disable() -> void:
	set_physics_process(false)
	
	for child in get_children():
		if child is RigidBody2D:
			child.freeze = true
	
	picked_up = false

func _physics_process(delta: float) -> void:
	if Input.is_action_pressed("ui_left"):
		left_arm_lower.apply_impulse(Vector2.LEFT * 6000 * delta)
	if Input.is_action_pressed("ui_right"):
		right_arm_lower.apply_impulse(Vector2.RIGHT * 6000 * delta)
		
	if Input.is_action_pressed("ui_up"):
		head.apply_impulse(Vector2.UP * 6000 * delta)
