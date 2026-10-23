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
@onready var timer: Timer = $Timer

var _state: State = State.READY
var _overlapping_parts: Array[RigidBody2D] = []
var _stuck_parts: Array[RigidBody2D] = []

var _drain_timer: float = 0.0

func _init() -> void:
	grid_shape = [
		[1, 1, 1],
		[1, 1, 1],
	]

func _ready() -> void:
	super._ready()
	if timer != null:
		timer.one_shot = true
		timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	_set_visual_state(&"retracted")

func _physics_process(delta: float) -> void:
	if _state == State.DISABLED:
		return

	_clean_parts()

	match _state:
		State.READY:
			if not _overlapping_parts.is_empty():
				_trigger_spikes()

		State.EXTENDED:
			_drain_timer += delta

			if _drain_timer >= DRAIN_INTERVAL:
				_drain_timer -= DRAIN_INTERVAL
				lose_durability(DRAIN_AMOUNT)
				if durability <= 0:
					return

			for part in _stuck_parts:
				if is_instance_valid(part):
					part.linear_velocity = Vector2.ZERO
					part.angular_velocity = 0.0

		State.COOLDOWN:
			if _overlapping_parts.is_empty():
				if timer != null:
					timer.stop()
				_state = State.READY

func _on_activate() -> void:
	_state = State.READY
	_drain_timer = 0.0
	if timer != null:
		timer.stop()
	_set_visual_state(&"retracted")

	if trigger_area != null:
		for body in trigger_area.get_overlapping_bodies():
			_on_trigger_area_body_entered(body)

func _on_deactivate() -> void:
	_release_stuck_parts()
	_overlapping_parts.clear()
	_drain_timer = 0.0
	if timer != null:
		timer.stop()
	_state = State.DISABLED
	_set_visual_state(&"retracted")

func _trigger_spikes() -> void:
	if _state == State.DISABLED:
		return
	_state = State.EXTENDED
	_drain_timer = 0.0
	if timer != null:
		timer.start(EXTEND_DURATION)
	_set_visual_state(&"extend")
	_slow_player()

	for part in _overlapping_parts:
		_stick_part(part)

func _retract_spikes() -> void:
	_release_stuck_parts()

	if _state == State.DISABLED:
		if timer != null:
			timer.stop()
		_set_visual_state(&"retracted")
		return

	_set_visual_state(&"retract")
	_clean_parts()
	if _overlapping_parts.is_empty():
		_state = State.READY
		if timer != null:
			timer.stop()
	else:
		_state = State.COOLDOWN
		if timer != null:
			timer.start(REARM_COOLDOWN)

func _on_broken() -> void:
	_release_stuck_parts()
	_state = State.DISABLED
	_overlapping_parts.clear()
	if timer != null:
		timer.stop()
	_set_visual_state(&"retracted")
	modulate = Color(0.6, 0.6, 0.6, 0.8)

func _on_trigger_area_body_entered(body: Node2D) -> void:
	var player := _get_player_from_body(body)
	var member := body as RigidBody2D
	if player == null or member == null:
		return

	if not _overlapping_parts.has(member):
		_overlapping_parts.append(member)

	if _state == State.DISABLED:
		return

	if _state == State.READY:
		_trigger_spikes()
	elif _state == State.EXTENDED:
		_slow_player()
		_stick_part(member)

func _on_trigger_area_body_exited(body: Node2D) -> void:
	if body is RigidBody2D:
		_overlapping_parts.erase(body)
		if _stuck_parts.has(body):
			body.set_deferred("freeze", false)
			_stuck_parts.erase(body)

	if _state == State.DISABLED:
		return

	if _state == State.COOLDOWN:
		_clean_parts()
		if _overlapping_parts.is_empty():
			if timer != null:
				timer.stop()
			_state = State.READY

func _on_timer_timeout() -> void:
	match _state:
		State.EXTENDED:
			_retract_spikes()
		State.COOLDOWN:
			_trigger_spikes()

func _stick_part(member: RigidBody2D) -> void:
	if not is_instance_valid(member):
		return
	member.linear_velocity = Vector2.ZERO
	member.angular_velocity = 0.0
	member.set_deferred("freeze", true)
	if not _stuck_parts.has(member):
		_stuck_parts.append(member)

func _release_stuck_parts() -> void:
	for part in _stuck_parts:
		if is_instance_valid(part):
			part.set_deferred("freeze", false)
	_stuck_parts.clear()

func _slow_player() -> void:
	var player := _get_player()
	if player == null:
		return

	player.multiply_velocity(VELOCITY_DAMP_FACTOR)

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

func _clean_parts() -> void:
	var i := _overlapping_parts.size() - 1
	while i >= 0:
		var part := _overlapping_parts[i]
		if not is_instance_valid(part) or not part.is_inside_tree():
			_overlapping_parts.remove_at(i)
		i -= 1

	var j := _stuck_parts.size() - 1
	while j >= 0:
		var part := _stuck_parts[j]
		if not is_instance_valid(part) or not part.is_inside_tree():
			_stuck_parts.remove_at(j)
		j -= 1

func _set_visual_state(anim_name: StringName) -> void:
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim_name):
		sprite.play(anim_name)

func _on_sprite_animation_finished() -> void:
	if sprite == null:
		return
	if sprite.animation == &"extend":
		_set_visual_state(&"extended")
	elif sprite.animation == &"retract":
		_set_visual_state(&"retracted")
