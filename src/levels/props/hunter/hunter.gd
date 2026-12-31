class_name Hunter extends Item
## Hunter prop for level 2. Its behaviour is driven by a small state machine:
##
## [codeblock]
## SITTING -> GETTING_READY -> READY <-> SHOOTING
##                              |
##                              v
##                             END
## [/codeblock]
##
## [b]SITTING[/b] shows random thoughts and waits for [method alert] (called when the prop is
## activated).
## [b]GETTING_READY[/b] thinks [constant START_THOUGHT], stands up with a little bounce, then
## dashes to the shooting spot ([member run_offset]) leaving speed trails, then moves to
## [b]READY[/b].
## [b]SHOOTING[/b] plays the throw (see [method play_throw]), letting go of a [Dagger] halfway,
## then moves back to [b]READY[/b] once the arm is back at rest.
## [b]READY[/b] aims for [member aim_duration], cocking the arm meanwhile, then shoots. Once all
## [member ammunition] is thrown, it moves to [b]END[/b] instead.
## [b]END[/b] thinks [constant NO_AMMO_THOUGHT] and does nothing more.
## Deactivating the prop sends it back to [b]SITTING[/b].

enum StateId {
	SITTING,
	GETTING_READY,
	READY,
	SHOOTING,
	END,
}

## Which states each state may move to. Anything else is refused by [StateMachine].
const TRANSITIONS: Dictionary[StateId, Array] = {
	StateId.SITTING: [StateId.GETTING_READY],
	StateId.GETTING_READY: [StateId.READY],
	StateId.READY: [StateId.SHOOTING, StateId.END],
	StateId.SHOOTING: [StateId.READY],
	StateId.END: [],
}

const DAGGER_SCENE: PackedScene = preload("res://src/levels/props/hunter/dagger.tscn")
const FOREARM_CLOSED_TEXTURE: Texture2D = preload("res://assets/level/props/hunter_forearm_closed.png")
const FOREARM_OPEN_TEXTURE: Texture2D = preload("res://assets/level/props/hunter_forearm_open.png")

const SITTING_ANIM: StringName = &"sitting"
const GETTING_UP_ANIM: StringName = &"getting_up"
const RUNNING_ANIM: StringName = &"running"
const UP_ANIM: StringName = &"up"

## Shown at random, one at a time, while [b]SITTING[/b].
const THOUGHTS: Array[String] = [
	"She's placing traps for herself, has she gone mad?",
	"I might finally be able to use these daggers...",
	"My brothers will be avenged, whatever it takes",
	"It seems I won't be her meal tonight",
]

const START_THOUGHT: String = "It's her"
const NO_AMMO_THOUGHT: String = "Damn, I'm out"

signal state_changed(from: StateId, to: StateId)
signal shot_fired

## Seconds spent aiming in [b]READY[/b] before each shot. The arm cocks over this whole time.
@export var aim_duration: float = 1.5
## Daggers thrown per run. Refilled when the prop is deactivated.
@export var ammunition: int = 4

@export_group("Getting ready")
## Scale of the sprite, relative to its scene scale, right when it stands up. It then bounces
## back to the scene scale. The sprite's origin is at its feet, so they stay on the ground.
@export var get_up_stretch: Vector2 = Vector2(0.9, 1.12)
## Seconds the bounce takes.
@export var get_up_duration: float = 0.35
## Where the hunter shoots from, relative to where it sits.
@export var run_offset: Vector2 = Vector2(-128.0, 0.0)
## Seconds the run to the shooting spot takes.
@export var run_duration: float = 0.25

@export_group("Throw")
## Rotations are in degrees. At 0 the arm (and the forearm, relative to the arm) points left,
## and they grow clockwise.
## Arm rotation at rest, hanging down. Also where it goes back to after each throw.
@export var arm_rest_angle: float = -90.0
## Arm rotation once cocked, at the end of [b]READY[/b].
@export var arm_cocked_angle: float = 85.0
## Forearm rotation once cocked. It keeps it through the wind up.
@export var forearm_cocked_angle: float = 109.0
## Arm rotation at the end of the wind up, the first part of the throw.
@export var arm_windup_angle: float = 46.0
## Seconds the wind up takes.
@export var windup_duration: float = 0.08
## Seconds the swing takes, from the wind up to the arm pointing where the dagger flies, with the
## forearm straight. The dagger leaves the hand when it ends.
@export var swing_duration: float = 0.07
## Seconds the arm stays stretched out, hand open, after letting go.
@export var follow_through_duration: float = 0.12
## Seconds the arm takes to go back to rest.
@export var recover_duration: float = 0.3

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
@onready var sprite: AnimatedSprite2D = $Sprite
## Where daggers are thrown from.
@onready var dagger_spawn: Marker2D = $Sprite/Arm/Forearm/DaggerSpawn
@onready var arm: Node2D = $Sprite/Arm
@onready var forearm: Sprite2D = $Sprite/Arm/Forearm
## Where the sprite sits, as set in the scene.
@onready var _sprite_home: Vector2 = sprite.position
@onready var _sprite_scale: Vector2 = sprite.scale

var state_machine: StateMachine
var _thought_tween: Tween
var _sprite_tween: Tween
var _arm_tween: Tween
var _last_thought: String = ""
## Daggers thrown since the last deactivation, freed on the next one.
var _daggers: Array[Dagger] = []
## Daggers left to throw this run.
@onready var ammo_left: int = ammunition

var player: Player

func _ready() -> void:
	thought_bubble.modulate.a = 0.0
	var states: Dictionary[StateId, HunterState] = {
		StateId.SITTING: SittingState.new(),
		StateId.GETTING_READY: GettingReadyState.new(),
		StateId.READY: ReadyState.new(),
		StateId.SHOOTING: ShootingState.new(),
		StateId.END: EndState.new(),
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
	_clear_daggers()
	ammo_left = ammunition

## Makes a sitting hunter start getting ready. Does nothing in any other state.
func alert() -> void:
	if state_machine.current_id == StateId.SITTING:
		state_machine.transition_to(StateId.GETTING_READY)

func get_state() -> StateId:
	return state_machine.current_id

func has_ammo() -> bool:
	return ammo_left > 0

## Where a dagger thrown now would fly: towards the player, or straight left without one.
func aim_direction() -> Vector2:
	if is_instance_valid(player):
		return player.get_current_global_position() - dagger_spawn.global_position
	return Vector2.LEFT

## Throws one dagger towards [param direction]. Called by [method play_throw] when the arm lets go.
func shoot(direction: Vector2) -> void:
	ammo_left -= 1
	var dagger: Dagger = DAGGER_SCENE.instantiate()
	# Not a child of the hunter: once thrown, the dagger must not follow it.
	get_parent().add_child(dagger)
	dagger.global_position = dagger_spawn.global_position
	dagger.launch(direction)
	_daggers = _daggers.filter(func(d) -> bool: return is_instance_valid(d))
	_daggers.append(dagger)
	shot_fired.emit()

func _clear_daggers() -> void:
	for dagger in _daggers:
		if is_instance_valid(dagger):
			dagger.queue_free()
	_daggers.clear()

## Switches the sprite between the sitting and the standing animation.
## Sitting also hides the arm, puts the sprite back where it sits and stops any getting ready
## animation. Either way the arm goes back to rest.
func set_standing(standing: bool) -> void:
	sprite.play(UP_ANIM if standing else SITTING_ANIM)
	_kill_arm_tween()
	_set_arm_pose(deg_to_rad(arm_rest_angle), 0.0)
	_set_hand_open(false)
	if not standing:
		arm.visible = false
		_kill_sprite_tween()
		_set_trails_emitting(false)
		sprite.position = _sprite_home
		sprite.scale = _sprite_scale

## Plays the getting ready animation: getting up with a bounce on the scale, then a dash with
## speed trails to the shooting spot while running, and back to up.
## Its [signal Tween.finished] marks the end of [b]GETTING_READY[/b].
func play_getting_ready() -> Tween:
	_kill_sprite_tween()
	sprite.position = _sprite_home
	sprite.scale = _sprite_scale * get_up_stretch
	sprite.play(GETTING_UP_ANIM)

	_sprite_tween = create_tween()
	# Back overshoots once past the scene scale: a single little bounce.
	_sprite_tween.tween_property(sprite, "scale", _sprite_scale, get_up_duration) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sprite_tween.tween_callback(sprite.play.bind(RUNNING_ANIM))
	_sprite_tween.tween_callback(_set_trails_emitting.bind(true))
	_sprite_tween.tween_property(sprite, "position", _sprite_home + run_offset, run_duration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sprite_tween.tween_callback(_set_trails_emitting.bind(false))
	_sprite_tween.tween_callback(sprite.play.bind(UP_ANIM))
	return _sprite_tween

## Cocks the arm, from wherever it is, over [member aim_duration]. Played by [b]READY[/b].
func play_cock() -> void:
	_kill_arm_tween()
	_arm_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_arm_tween.tween_property(arm, "rotation", deg_to_rad(arm_cocked_angle), aim_duration)
	_arm_tween.tween_property(forearm, "rotation", deg_to_rad(forearm_cocked_angle), aim_duration)

## Plays the throw: a quick wind up, a swing that ends with the arm pointing where the dagger
## flies, the dagger let go with the hand opening, a short follow through, then back to rest.
## Its [signal Tween.finished] marks the end of [b]SHOOTING[/b].
func play_throw() -> Tween:
	# Aimed once, before the swing, so the arm ends up pointing exactly where the dagger flies.
	var direction := aim_direction()
	var windup := deg_to_rad(arm_windup_angle)
	# At rotation 0 the arm points left, so it points along direction at direction.angle() - PI,
	# measured in the sprite's frame. Taken as the closest turn from the wind up.
	var release := windup + angle_difference(windup, direction.angle() - PI - sprite.global_rotation)
	var rest := deg_to_rad(arm_rest_angle)

	_kill_arm_tween()
	_arm_tween = create_tween()
	_arm_tween.tween_property(arm, "rotation", windup, windup_duration) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_arm_tween.parallel().tween_property(forearm, "rotation", deg_to_rad(forearm_cocked_angle), windup_duration) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Speeds up into the release, like a real throw.
	_arm_tween.tween_property(arm, "rotation", release, swing_duration) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_arm_tween.parallel().tween_property(forearm, "rotation", 0.0, swing_duration) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_arm_tween.tween_callback(_set_hand_open.bind(true))
	_arm_tween.tween_callback(shoot.bind(direction))
	_arm_tween.tween_interval(follow_through_duration)
	# Closest turn back to rest, then snapped to the exact rest value (same angle, no visible jump)
	# so the next cock always starts from it.
	_arm_tween.tween_property(arm, "rotation", release + angle_difference(release, rest), recover_duration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_arm_tween.tween_callback(_set_arm_pose.bind(rest, 0.0))
	_arm_tween.tween_callback(_set_hand_open.bind(false))
	return _arm_tween

func _set_arm_pose(arm_rotation: float, forearm_rotation: float) -> void:
	arm.rotation = arm_rotation
	forearm.rotation = forearm_rotation

func _set_hand_open(open: bool) -> void:
	forearm.texture = FOREARM_OPEN_TEXTURE if open else FOREARM_CLOSED_TEXTURE

func _kill_arm_tween() -> void:
	if _arm_tween != null and _arm_tween.is_valid():
		_arm_tween.kill()

## Speed trails only record while running. The points already there fade out on their own.
func _set_trails_emitting(value: bool) -> void:
	for child in get_children():
		if child is SpeedTrail:
			child.emitting = value

func _kill_sprite_tween() -> void:
	if _sprite_tween != null and _sprite_tween.is_valid():
		_sprite_tween.kill()

## Starts showing thoughts, one after the other, until [method stop_thinking].
func start_thinking() -> void:
	_show_random_thought()

## Fades out the current thought and shows no more.
func stop_thinking() -> void:
	_kill_thought_tween()
	_thought_tween = create_tween()
	_thought_tween.tween_property(thought_bubble, "modulate:a", 0.0, thought_fade_duration)

## Shows [param thought] once, replacing any thought on screen and stopping any cycle of
## [method start_thinking].
func think(thought: String) -> void:
	_show_thought(thought)

## Shows one random thought, then queues the next one after [member thought_pause].
func _show_random_thought() -> void:
	var tween := _show_thought(_pick_thought())
	tween.tween_interval(thought_pause)
	# Not tween_callback: _show_thought kills the current tween, which it must not do while it runs.
	tween.finished.connect(_show_random_thought)

## Shows [param thought] once: it fades in, slides for [member thought_duration] and fades out.
## Returns its tween, still open for more steps.
func _show_thought(thought: String) -> Tween:
	thought_bubble.text = thought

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
	return _thought_tween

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


## Standing up, then running to the shooting spot. See [method Hunter.play_getting_ready].
class GettingReadyState extends HunterState:
	func enter() -> void:
		hunter.think(START_THOUGHT)
		# A method, not a lambda: a lambda capturing the state would be kept alive by the tween.
		# If the animation is cut short (back to SITTING), the tween is killed and never finishes.
		hunter.play_getting_ready().finished.connect(_on_animation_finished)

	func _on_animation_finished() -> void:
		transition_to(StateId.READY)


## Aiming, cocking the arm. Shoots once the aim time is over, or gives up when out of daggers.
class ReadyState extends HunterState:
	func enter() -> void:
		hunter.arm.visible = true
		if hunter.has_ammo():
			hunter.play_cock()

	func physics_update(_delta: float) -> void:
		if not hunter.has_ammo():
			transition_to(StateId.END)
		elif time_in_state >= hunter.aim_duration:
			transition_to(StateId.SHOOTING)


## Plays the throw, which lets the dagger go, and leaves once the arm is back at rest.
## See [method Hunter.play_throw].
class ShootingState extends HunterState:
	func enter() -> void:
		# A method, not a lambda, for the same reason as in GettingReadyState.
		hunter.play_throw().finished.connect(_on_animation_finished)

	func _on_animation_finished() -> void:
		transition_to(StateId.READY)


## Out of daggers. Says so once, then stays here until deactivated.
class EndState extends HunterState:
	func enter() -> void:
		hunter.think(NO_AMMO_THOUGHT)

#endregion
