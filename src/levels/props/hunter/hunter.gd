class_name Hunter extends Item
## Hunter prop for level 2. Its behaviour is driven by a small state machine:
##
## [codeblock]
## SITTING -> GETTING_READY -> READY <-> SHOOTING
## [/codeblock]
##
## [b]SITTING[/b] waits for [method alert] (called when the prop is activated).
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

signal state_changed(from: StateId, to: StateId)
signal shot_fired

## Seconds spent standing up before being ready.
@export var getting_ready_duration: float = 1.0
## Seconds spent aiming in [b]READY[/b] before each shot.
@export var aim_duration: float = 1.5
## Seconds the shot lasts (recoil, reload) before going back to [b]READY[/b].
@export var shoot_duration: float = 0.5

var state_machine: StateMachine


func _ready() -> void:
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


## Idle. Leaves only when [method Hunter.alert] is called.
class SittingState extends HunterState:
	pass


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
