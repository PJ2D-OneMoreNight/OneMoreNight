class_name Player extends Item

@onready var body_lower: RigidBody2D = $BodyLower
@onready var left_arm_lower: RigidBody2D = $LeftArmLower
@onready var right_arm_lower: RigidBody2D = $RightArmLower
@onready var head: RigidBody2D = $Head
@onready var left_leg_lower: RigidBody2D = $LeftLegLower
@onready var body_upper: RigidBody2D = $BodyUpper

var is_active: bool = false
var dragged_body: RigidBody2D = null
var drag_offset: Vector2 = Vector2.ZERO

func _init() -> void:
	grid_shape = [
		[1, 1, 1],
		[1, 1, 1],
		[1, 1, 1],
		[1, 1, 1],
		[1, 1, 1],
		[1, 1, 1],
	]

func _ready() -> void:
	super._ready()
	for child in get_children():
		if child is RigidBody2D:
			child.input_event.connect(_on_body_part_input_event.bind(child))
	DebugManager.debug_mode_toggled.connect(_on_debug_mode_toggled)
	_on_debug_mode_toggled(DebugManager.debug_mode)

# Infinite durability
func lose_durability(_amount: int = 1) -> int:
	return durability

func _on_activate() -> void:
	is_active = true
	set_physics_process(true)
	
	for child in get_children():
		if child is RigidBody2D:
			child.freeze = false

func _on_deactivate() -> void:
	is_active = false
	_release_dragged_body()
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

func _input(event: InputEvent) -> void:
	if dragged_body != null and event is InputEventMouseButton:
		if event.is_action_released("select_item"):
			_release_dragged_body()

func _physics_process(_delta: float) -> void:
	if not DebugManager.debug_mode:
		return

	if is_active and dragged_body != null and is_instance_valid(dragged_body):
		var target_pos := get_global_mouse_position() + drag_offset
		var to_target := target_pos - dragged_body.global_position
		dragged_body.linear_velocity = to_target * 25.0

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

func _on_debug_mode_toggled(val: bool) -> void:
	for child in get_children():
		if child is RigidBody2D:
			child.input_pickable = val
	if not val:
		_release_dragged_body()

func _on_body_part_input_event(
	_viewport: Node,
	event: InputEvent,
	_shape_idx: int,
	body_part: RigidBody2D
) -> void:
	if not is_active or not DebugManager.debug_mode:
		return
	if event.is_action_pressed("select_item") and dragged_body == null:
		dragged_body = body_part
		drag_offset = body_part.global_position - get_global_mouse_position()

func _release_dragged_body() -> void:
	dragged_body = null
	drag_offset = Vector2.ZERO
