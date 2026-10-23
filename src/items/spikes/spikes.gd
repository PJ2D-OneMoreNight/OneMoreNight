class_name Spikes
extends Item

enum State {
	READY,
	EXTENDED,
	COOLDOWN,
	DISABLED,
}

const EXTEND_DURATION: float = 3.0
const REARM_COOLDOWN: float = 3.0
const VELOCITY_DAMP_FACTOR: float = 0.15
const DRAIN_INTERVAL: float = 0.1
const DRAIN_AMOUNT: int = 1

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var trigger_area: Area2D = $TriggerArea

var _state: State = State.READY
var _active: bool = false
var _overlapping_parts: Array[RigidBody2D] = []

var _extend_timer: float = 0.0
var _cooldown_timer: float = 0.0
var _drain_timer: float = 0.0

func _init() -> void:
	grid_shape = [
		[1, 1, 1],
		[1, 1, 1],
	]

func _ready() -> void:
	super._ready()
	_set_visual_state(&"retracted")

func _physics_process(delta: float) -> void:
	if not _active or _state == State.DISABLED:
		return

	_clean_overlapping_parts()

	match _state:
		State.READY:
			if not _overlapping_parts.is_empty():
				_trigger_spikes()

		State.EXTENDED:
			_extend_timer -= delta
			_drain_timer += delta

			if _drain_timer >= DRAIN_INTERVAL:
				_drain_timer -= DRAIN_INTERVAL
				lose_durability(DRAIN_AMOUNT)
				if durability <= 0:
					return

			for part in _overlapping_parts:
				if is_instance_valid(part):
					part.linear_velocity *= (1.0 - 0.75 * delta)

			if _extend_timer <= 0.0:
				_retract_spikes()

		State.COOLDOWN:
			if _overlapping_parts.is_empty():
				_state = State.READY
				_cooldown_timer = 0.0
			else:
				_cooldown_timer -= delta
				if _cooldown_timer <= 0.0:
					_trigger_spikes()

func _on_activate() -> void:
	_active = true
	if _state != State.DISABLED:
		_state = State.READY
		_extend_timer = 0.0
		_cooldown_timer = 0.0
		_drain_timer = 0.0
		_set_visual_state(&"retracted")

func _on_deactivate() -> void:
	_active = false
	_overlapping_parts.clear()
	_extend_timer = 0.0
	_cooldown_timer = 0.0
	_drain_timer = 0.0
	if _state != State.DISABLED:
		_state = State.READY
		_set_visual_state(&"retracted")

func _trigger_spikes() -> void:
	if _state == State.DISABLED or not _active:
		return
	_state = State.EXTENDED
	_extend_timer = EXTEND_DURATION
	_drain_timer = 0.0
	_set_visual_state(&"extend")
	_slow_player()

func _retract_spikes() -> void:
	if _state == State.DISABLED:
		_set_visual_state(&"retracted")
		return

	_set_visual_state(&"retract")
	_clean_overlapping_parts()
	if _overlapping_parts.is_empty():
		_state = State.READY
		_cooldown_timer = 0.0
	else:
		_state = State.COOLDOWN
		_cooldown_timer = REARM_COOLDOWN

func _on_broken() -> void:
	_state = State.DISABLED
	_overlapping_parts.clear()
	_set_visual_state(&"retracted")
	modulate = Color(0.6, 0.6, 0.6, 0.8)

func _on_trigger_area_body_entered(body: Node2D) -> void:
	var player := _get_player_from_body(body)
	var member := body as RigidBody2D
	if player == null or member == null:
		return

	if not _overlapping_parts.has(member):
		_overlapping_parts.append(member)

	if not _active or _state == State.DISABLED:
		return

	if _state == State.READY:
		_trigger_spikes()
	elif _state == State.EXTENDED:
		_slow_player()

func _on_trigger_area_body_exited(body: Node2D) -> void:
	if body is RigidBody2D:
		_overlapping_parts.erase(body)

	if not _active or _state == State.DISABLED:
		return

	if _state == State.COOLDOWN:
		_clean_overlapping_parts()
		if _overlapping_parts.is_empty():
			_state = State.READY
			_cooldown_timer = 0.0

func _slow_player() -> void:
	var player := _get_player()
	if player == null:
		return

	for child in player.get_children():
		if child is RigidBody2D:
			child.linear_velocity *= VELOCITY_DAMP_FACTOR
			child.angular_velocity *= VELOCITY_DAMP_FACTOR

func _get_player_from_body(body: Node) -> Player:
	var cur: Node = body
	while cur != null:
		if cur is Player:
			return cur as Player
		cur = cur.get_parent()
	return null

func _get_player() -> Player:
	for body in _overlapping_parts:
		if is_instance_valid(body):
			var player := _get_player_from_body(body)
			if player != null:
				return player
	return null

func _clean_overlapping_parts() -> void:
	var i := _overlapping_parts.size() - 1
	while i >= 0:
		var part := _overlapping_parts[i]
		if not is_instance_valid(part) or not part.is_inside_tree():
			_overlapping_parts.remove_at(i)
		i -= 1

func _set_visual_state(anim_name: StringName) -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim_name):
		sprite.play(anim_name)

func _on_sprite_animation_finished() -> void:
	if sprite == null:
		return
	if sprite.animation == &"extend":
		_set_visual_state(&"extended")
	elif sprite.animation == &"retract":
		_set_visual_state(&"retracted")
