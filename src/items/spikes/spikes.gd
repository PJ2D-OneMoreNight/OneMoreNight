class_name Spikes
extends Item

enum State {
	READY,
	TRIGGERING,
	EXTENDED,
	COOLDOWN,
	DISABLED,
}

const TRIGGER_DELAY: float = 0.1
const EXTEND_DURATION: float = 3.0
const REARM_COOLDOWN: float = 3.0
const VELOCITY_DAMP_FACTOR: float = 0.15
const DRAIN_INTERVAL: float = 0.1
const DRAIN_AMOUNT: int = 1
const FREEZE_DURATION: float = 0.2
const SLOW_SPEED: float = 25.0
const INITIAL_IMPALE_DAMAGE: float = 10.0
const TICK_DAMAGE: float = 2.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var trigger_area: Area2D = $TriggerArea
@onready var timer: Timer = $Timer
@onready var damage_timer: Timer = $DamageTimer

var _state: State = State.READY
var _overlapping_parts: Array[RigidBody2D] = []
var _stuck_parts: Array[RigidBody2D] = []
var _frozen_parts: Dictionary = {}

var _drain_timer: float = 0.0

func _init() -> void:
	grid_shape = [
		[1, 1, 1],
		[1, 1, 1],
	]

func _ready() -> void:
	super._ready()
	timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	damage_timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	trigger_area.monitoring = false
	sprite.play(&"retracted")

func _physics_process(delta: float) -> void:
	if _state != State.EXTENDED:
		return

	_drain_timer += delta
	if _drain_timer >= DRAIN_INTERVAL:
		_drain_timer -= DRAIN_INTERVAL
		lose_durability(DRAIN_AMOUNT)
		if _state != State.EXTENDED:
			return

	for part in _stuck_parts:
		if not is_instance_valid(part):
			continue

		if _frozen_parts.has(part):
			var time_left: float = _frozen_parts[part] - delta
			if time_left <= 0.0:
				_frozen_parts.erase(part)
				part.set_deferred("freeze", false)
			else:
				_frozen_parts[part] = time_left
				part.linear_velocity = Vector2.ZERO
				part.angular_velocity = 0.0
		else:
			part.linear_velocity = part.linear_velocity.limit_length(SLOW_SPEED)
			part.angular_velocity = clampf(part.angular_velocity, -1.0, 1.0)

func _on_activate() -> void:
	_state = State.READY
	_drain_timer = 0.0
	timer.stop()
	damage_timer.stop()
	sprite.play(&"retracted")
	trigger_area.set_deferred("monitoring", true)

func _on_deactivate() -> void:
	_release_stuck_parts()
	_overlapping_parts.clear()
	_drain_timer = 0.0
	timer.stop()
	damage_timer.stop()
	_state = State.DISABLED
	sprite.play(&"retracted")
	trigger_area.set_deferred("monitoring", false)

func _trigger_spikes() -> void:
	if _state == State.DISABLED:
		return
	_state = State.EXTENDED
	_drain_timer = 0.0
	timer.start(EXTEND_DURATION)
	damage_timer.start()
	sprite.play(&"extend")
	_slow_player()

	for part in _overlapping_parts:
		_stick_part(part)

func _retract_spikes() -> void:
	damage_timer.stop()
	_release_stuck_parts()
	sprite.play(&"retract")
	_clean_parts()
	if _overlapping_parts.is_empty():
		_state = State.READY
		timer.stop()
	else:
		_state = State.COOLDOWN
		timer.start(REARM_COOLDOWN)

func _on_broken() -> void:
	damage_timer.stop()
	_release_stuck_parts()
	_state = State.DISABLED
	_overlapping_parts.clear()
	timer.stop()
	sprite.play(&"retracted")
	modulate = Color(0.6, 0.6, 0.6, 0.8)
	trigger_area.set_deferred("monitoring", false)

func _on_trigger_area_body_entered(body: Node2D) -> void:
	var player := _get_player_from_body(body)
	var member := body as RigidBody2D
	if player == null or member == null:
		return

	var was_empty := _overlapping_parts.is_empty()
	if not _overlapping_parts.has(member):
		_overlapping_parts.append(member)

	if _state == State.DISABLED:
		return

	if _state == State.READY:
		if was_empty:
			_state = State.TRIGGERING
			timer.start(TRIGGER_DELAY)
		else:
			_trigger_spikes()
	elif _state == State.EXTENDED:
		player.multiply_velocity(VELOCITY_DAMP_FACTOR)
		_stick_part(member)

func _on_trigger_area_body_exited(body: Node2D) -> void:
	var member := body as RigidBody2D
	if member != null:
		_overlapping_parts.erase(member)
		_frozen_parts.erase(member)
		if _stuck_parts.has(member):
			member.set_deferred("freeze", false)
			_stuck_parts.erase(member)

	if _state == State.DISABLED:
		return

	if _state == State.TRIGGERING or _state == State.COOLDOWN:
		_clean_parts()
		if _overlapping_parts.is_empty():
			timer.stop()
			_state = State.READY

func _on_timer_timeout() -> void:
	match _state:
		State.TRIGGERING:
			_trigger_spikes()
		State.EXTENDED:
			_retract_spikes()
		State.COOLDOWN:
			_trigger_spikes()

func _on_damage_timer_timeout() -> void:
	var player := _get_player()
	if player == null:
		return

	for part in _stuck_parts:
		if is_instance_valid(part):
			player.take_damage(TICK_DAMAGE, part)

func _stick_part(member: RigidBody2D) -> void:
	if not is_instance_valid(member):
		return
	member.linear_velocity = Vector2.ZERO
	member.angular_velocity = 0.0
	member.set_deferred("freeze", true)
	_frozen_parts[member] = FREEZE_DURATION
	if not _stuck_parts.has(member):
		_stuck_parts.append(member)
		var player := _get_player_from_body(member)
		if player != null:
			player.take_damage(INITIAL_IMPALE_DAMAGE, member)

func _release_stuck_parts() -> void:
	for part in _stuck_parts:
		if is_instance_valid(part):
			part.set_deferred("freeze", false)
	_stuck_parts.clear()
	_frozen_parts.clear()

func _slow_player() -> void:
	var player := _get_player()
	if player != null:
		player.multiply_velocity(VELOCITY_DAMP_FACTOR)

func _get_player_from_body(body: Node) -> Player:
	var current: Node = body
	while is_instance_valid(current) and not (current is Player):
		current = current.get_parent()
	return current as Player

func _get_player() -> Player:
	for body in _overlapping_parts:
		if is_instance_valid(body):
			var player := _get_player_from_body(body)
			if player != null:
				return player
	return null

func _clean_parts() -> void:
	_overlapping_parts = _overlapping_parts.filter(func(p: RigidBody2D) -> bool: return is_instance_valid(p) and p.is_inside_tree())
	_stuck_parts = _stuck_parts.filter(func(p: RigidBody2D) -> bool: return is_instance_valid(p) and p.is_inside_tree())
	for part in _frozen_parts.keys():
		if not is_instance_valid(part) or not part.is_inside_tree():
			_frozen_parts.erase(part)

func _on_sprite_animation_finished() -> void:
	if sprite.animation == &"extend":
		sprite.play(&"extended")
	elif sprite.animation == &"retract":
		sprite.play(&"retracted")
