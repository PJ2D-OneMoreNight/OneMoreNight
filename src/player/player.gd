class_name Player extends Node2D

@onready var body_lower: RigidBody2D = $BodyLower
@onready var left_arm_lower: RigidBody2D = $LeftArmLower
@onready var right_arm_lower: RigidBody2D = $RightArmLower
@onready var head: RigidBody2D = $Head

func _physics_process(delta: float) -> void:
	if Input.is_action_pressed("ui_left"):
		left_arm_lower.apply_impulse(Vector2.LEFT * 6000 * delta)
	if Input.is_action_pressed("ui_right"):
		right_arm_lower.apply_impulse(Vector2.RIGHT * 6000 * delta)
		
	if Input.is_action_pressed("ui_up"):
		head.apply_impulse(Vector2.UP * 6000 * delta)
