class_name Crucifix extends Item

@onready var collision_body: StaticBody2D = $StaticBody2D
@onready var collision_shape: CollisionShape2D = $StaticBody2D/CollisionShape2D

const MIN_COLLISION_DAMAGE: float = 5.0
const MAX_COLLISION_DAMAGE: float = 100.0
const IMPACT_DAMAGE_SCALE: float = 0.005
const OUTWARD_IMPULSE_SPEED: float = 35.0

var _collision_active: bool = false
var _last_body_velocities: Dictionary[PlayerPart, Vector2] = {}

func _init() -> void:
	grid_shape = [
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
	]

func _on_activate() -> void:
	_collision_active = true
	set_physics_process(true)
	_connect_player_parts()
	collision_body.set_deferred("collision_layer", 2)

func _on_deactivate() -> void:
	_collision_active = false
	set_physics_process(false)
	collision_body.set_deferred("collision_layer", 0)

func _physics_process(_delta: float) -> void:
	var invalid_parts: Array[PlayerPart] = []
	for body_part in _last_body_velocities:
		if is_instance_valid(body_part):
			_last_body_velocities[body_part] = body_part.linear_velocity
		else:
			invalid_parts.append(body_part)
	for body_part in invalid_parts:
		_last_body_velocities.erase(body_part)

func _connect_player_parts() -> void:
	for node in get_tree().root.find_children("*", "PlayerPart", true, false):
		var body_part := node as PlayerPart
		if body_part == null or not is_instance_valid(body_part.player):
			continue

		var callback := _on_player_part_body_entered.bind(body_part)
		if not body_part.body_entered.is_connected(callback):
			body_part.body_entered.connect(callback)
		_last_body_velocities[body_part] = body_part.linear_velocity

func _on_player_part_body_entered(body: Node, body_part: PlayerPart) -> void:
	if not _collision_active or body != collision_body:
		return
	if not is_instance_valid(body_part.player):
		return

	var outward_direction := body_part.global_position - collision_shape.global_position
	if outward_direction.is_zero_approx():
		outward_direction = Vector2.UP
	else:
		outward_direction = outward_direction.normalized()
	_apply_outward_impulse.call_deferred(body_part, outward_direction)

	var previous_velocity: Vector2 = _last_body_velocities.get(
		body_part, body_part.linear_velocity
	)
	var impact_damage: float = (
		body_part.mass
		* (previous_velocity - body_part.linear_velocity).length()
		* IMPACT_DAMAGE_SCALE
	)
	if impact_damage < MIN_COLLISION_DAMAGE:
		return

	body_part.player.take_damage(minf(impact_damage, MAX_COLLISION_DAMAGE), body_part)

func _apply_outward_impulse(body_part: PlayerPart, direction: Vector2) -> void:
	if not _collision_active or not is_instance_valid(body_part):
		return
	body_part.apply_central_impulse(direction * body_part.mass * OUTWARD_IMPULSE_SPEED)
