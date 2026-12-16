class_name Hunter extends Item
## Hunter prop for level 2. Its behaviour is driven by a small state machine:
##
## [codeblock]
## SITTING -> GETTING_READY -> READY <-> SHOOTING
## [/codeblock]
##
## [b]SITTING[/b] shows random thoughts and waits for [method alert] (called when the prop is
## activated).
## [b]GETTING_READY[/b] and [b]SHOOTING[/b] last a fixed time, then move to [b]READY[/b].
## [b]READY[/b] aims for [member aim_duration], then shoots.
## Deactivating the prop sends it back to [b]SITTING[/b].

enum StateId {
	SITTING,
	GETTING_READY,
	READY,
	SHOOTING,
}

## Which states each state may move to. Anything else is refused by [StateMachine].
const TRANSITIONS: Dictionary[StateId, Array] = {
	StateId.SITTING: [StateId.GETTING_READY],
	StateId.GETTING_READY: [StateId.READY],
	StateId.READY: [StateId.SHOOTING],
	StateId.SHOOTING: [StateId.READY],
}

const SITTING_TEXTURE: Texture2D = preload("res://assets/level/props/hunter_sitting.png")
const STANDING_TEXTURE: Texture2D = preload("res://assets/level/props/hunter.png")

## Shown at random, one at a time, while [b]SITTING[/b].
const THOUGHTS: Array[String] = [
	"Phrase 1",
	"Phrase 2",
	"Phrase 3",
	"Phrase 4",
]

signal state_changed(from: StateId, to: StateId)
signal shot_fired

## Seconds spent standing up before being ready.
@export var getting_ready_duration: float = 1.0
## Seconds spent aiming in [b]READY[/b] before each shot.
@export var aim_duration: float = 1.5
## Seconds the shot lasts (recoil, reload) before going back to [b]READY[/b].
@export var shoot_duration: float = 0.5

@export_group("Thoughts")
## Seconds each thought stays on screen, sliding left to right.
@export var thought_duration: float = 1.5
## Seconds of the fade in at the start of a thought, and of the fade out at its end.
@export var thought_fade_duration: float = 0.3
## Seconds without a thought between two thoughts.
@export var thought_pause: float = 0.5
## Center of the area where a thought starts, relative to the hunter's origin.
@export var thought_origin: Vector2 = Vector2(0.0, -48.0)
## How far from [member thought_origin] a thought may start, in each direction.
@export var thought_spread: Vector2 = Vector2(16.0, 6.0)
## How far a thought slides to the right.
@export var thought_slide: float = 24.0
@export_group("")

@onready var thought_bubble: RichTextLabel = $ThoughtBubble
@onready var sprite: Sprite2D = $Sprite2D

var state_machine: StateMachine
var _thought_tween: Tween
var _last_thought: String = ""


func _ready() -> void:
	thought_bubble.modulate.a = 0.0
	var states: Dictionary[StateId, HunterState] = {
		StateId.SITTING: SittingState.new(),
		StateId.GETTING_READY: GettingReadyState.new(),
		StateId.READY: ReadyState.new(),
		StateId.SHOOTING: ShootingState.new(),
	}
	state_machine = StateMachine.new(self, StateId.SITTING, states)
	state_machine.state_changed.connect(state_changed.emit)
	# Item._ready deactivates props, so the machine has to exist before it runs.
	super()

func _physics_process(delta: float) -> void:
	state_machine.physics_update(delta)

func _on_activate() -> void:
	set_physics_process(true)
	alert()

func _on_deactivate() -> void:
	set_physics_process(false)
	state_machine.reset()

## Makes a sitting hunter start getting ready. Does nothing in any other state.
func alert() -> void:
	if state_machine.current_id == StateId.SITTING:
		state_machine.transition_to(StateId.GETTING_READY)

func get_state() -> StateId:
	return state_machine.current_id

## Fires one shot. Called by [ShootingState] when it starts.
func shoot() -> void:
	shot_fired.emit()

## Switches the sprite between the sitting and the standing texture.
func set_standing(standing: bool) -> void:
	sprite.texture = STANDING_TEXTURE if standing else SITTING_TEXTURE

## Starts showing thoughts, one after the other, until [method stop_thinking].
func start_thinking() -> void:
	_show_thought()

## Fades out the current thought and shows no more.
func stop_thinking() -> void:
	_kill_thought_tween()
	_thought_tween = create_tween()
	_thought_tween.tween_property(thought_bubble, "modulate:a", 0.0, thought_fade_duration)

## Shows one random thought, then queues the next one.
func _show_thought() -> void:
	thought_bubble.text = _pick_thought()

	var start := thought_origin - thought_bubble.size * 0.5 + Vector2(
		randf_range(-thought_spread.x, thought_spread.x),
		randf_range(-thought_spread.y, thought_spread.y),
	)
	thought_bubble.position = start
	thought_bubble.modulate.a = 0.0

	_kill_thought_tween()
	_thought_tween = create_tween()
	# The slide runs for the whole thought; both fades run alongside it, so it never stops moving.
	_thought_tween.tween_property(thought_bubble, "position:x", start.x + thought_slide, thought_duration) \
			.set_trans(Tween.TRANS_LINEAR)
	_thought_tween.parallel().tween_property(thought_bubble, "modulate:a", 1.0, thought_fade_duration) \
			.from(0.0)
	_thought_tween.parallel().tween_property(thought_bubble, "modulate:a", 0.0, thought_fade_duration) \
			.from(1.0).set_delay(thought_duration - thought_fade_duration)
	_thought_tween.tween_interval(thought_pause)
	# Not tween_callback: _show_thought kills the current tween, which it must not do while it runs.
	_thought_tween.finished.connect(_show_thought)

## A random entry of [constant THOUGHTS], never the same one twice in a row.
func _pick_thought() -> String:
	var options := THOUGHTS.filter(func(thought: String) -> bool: return thought != _last_thought)
	if options.is_empty():
		options = THOUGHTS
	_last_thought = options.pick_random()
	return _last_thought

func _kill_thought_tween() -> void:
	if _thought_tween != null and _thought_tween.is_valid():
		_thought_tween.kill()


#region State machine

## Owns the states of a [Hunter] and moves between them, following [constant TRANSITIONS].
class StateMachine extends RefCounted:
	signal state_changed(from: StateId, to: StateId)

	var hunter: Hunter
	var initial_id: StateId
	var current_id: StateId
	var current: HunterState
	var _states: Dictionary[StateId, HunterState] = {}
	var _transitioning: bool = false

	func _init(p_hunter: Hunter, initial: StateId, states: Dictionary[StateId, HunterState]) -> void:
		hunter = p_hunter
		initial_id = initial
		_states = states
		for id: StateId in _states:
			var state := _states[id]
			state.hunter = hunter
			state.id = id
		_enter(initial_id)

	func physics_update(delta: float) -> void:
		current.time_in_state += delta
		current.physics_update(delta)

	## Moves to [param to] if [constant TRANSITIONS] allows it. Returns [code]true[/code] on success.
	func transition_to(to: StateId) -> bool:
		if _transitioning:
			push_error("Hunter: transition to %s requested while changing state." % StateId.find_key(to))
			return false
		if to not in TRANSITIONS.get(current_id, []):
			push_error("Hunter: invalid transition %s -> %s." % [StateId.find_key(current_id), StateId.find_key(to)])
			return false
		_change(to)
		return true

	## Goes back to the initial state, skipping the transition rules.
	func reset() -> void:
		if current_id != initial_id:
			_change(initial_id)
		else:
			current.time_in_state = 0.0

	func _change(to: StateId) -> void:
		var from := current_id
		_transitioning = true
		current.exit()
		_enter(to)
		_transitioning = false
		state_changed.emit(from, to)

	func _enter(id: StateId) -> void:
		current_id = id
		current = _states[id]
		current.time_in_state = 0.0
		current.enter()


## Base class of the hunter's states.
@abstract class HunterState extends RefCounted:
	## Not a reference to the [StateMachine]: it owns the states, so that would be a cycle and leak.
	var hunter: Hunter
	var id: StateId
	## Seconds since this state was entered. Updated by [StateMachine].
	var time_in_state: float = 0.0

	func enter() -> void:
		pass

	func exit() -> void:
		pass

	func physics_update(_delta: float) -> void:
		pass

	func transition_to(to: StateId) -> bool:
		return hunter.state_machine.transition_to(to)


## Idle, thinking out loud. Leaves only when [method Hunter.alert] is called.
class SittingState extends HunterState:
	func enter() -> void:
		hunter.set_standing(false)
		hunter.start_thinking()

	func exit() -> void:
		hunter.set_standing(true)
		hunter.stop_thinking()


## Standing up and grabbing the weapon.
class GettingReadyState extends HunterState:
	func physics_update(_delta: float) -> void:
		if time_in_state >= hunter.getting_ready_duration:
			transition_to(StateId.READY)


## Aiming. Shoots once the aim time is over.
class ReadyState extends HunterState:
	func physics_update(_delta: float) -> void:
		if time_in_state >= hunter.aim_duration:
			transition_to(StateId.SHOOTING)


## Fires on entering, then waits for the shot to end.
class ShootingState extends HunterState:
	func enter() -> void:
		hunter.shoot()

	func physics_update(_delta: float) -> void:
		if time_in_state >= hunter.shoot_duration:
			transition_to(StateId.READY)

#endregion
