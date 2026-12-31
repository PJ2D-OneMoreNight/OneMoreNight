class_name Dagger extends Area2D
## Dagger thrown by the [Hunter]. Flies in a straight line at a constant speed. When it hits a
## body it keeps going for [member lodge_delay] seconds, sinking into it, then stops and becomes
## a child of that body, so it follows it from then on.
## A dagger that hits the player also makes them take more damage from everything for the rest of the run.

@onready var speed_trail: SpeedTrail = $SpeedTrail

const STAB_DAMAGE: float = 50
## Added to the player's damage taken multiplier by each dagger that hits them.
const DAMAGE_TAKEN_BONUS: float = 0.1

signal lodged(target: Node2D)

## Pixels per second.
@export var speed: float = 900.0
## Seconds the dagger keeps flying after the hit before it stops.
@export var lodge_delay: float = 0.02
## Seconds before a dagger that hit nothing frees itself.
@export var lifetime: float = 5.0

var direction: Vector2 = Vector2.RIGHT
var _target: Node2D
var _time_since_hit: float = 0.0
var _time_alive: float = 0.0
var _lodged: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)

## Starts the flight towards [param dir], turning the dagger to face it.
func launch(dir: Vector2) -> void:
	direction = dir.normalized()
	rotation = direction.angle()
	speed_trail.emitting = true

func is_lodged() -> bool:
	return _lodged

func _physics_process(delta: float) -> void:
	if _lodged:
		return

	global_position += direction * speed * delta

	if _target == null:
		_time_alive += delta
		if _time_alive >= lifetime:
			queue_free()
		return

	_time_since_hit += delta
	if _time_since_hit >= lodge_delay:
		_lodge()

func _on_body_entered(body: Node2D) -> void:
	if _target != null or _lodged:
		return
	_target = body
	
	if !(body is PlayerPart) or (body as PlayerPart).player == null:
		return
	
	var player: Player = (body as PlayerPart).player
	player.take_damage(STAB_DAMAGE, body, 1, self, false)
	player.increase_damage_taken_multiplier(DAMAGE_TAKEN_BONUS)

func _lodge() -> void:
	_lodged = true
	speed_trail.emitting = false
	set_physics_process(false)
	set_deferred("monitoring", false)
	# Deferred: reparenting removes the area from the tree, which is not allowed mid physics step.
	_attach.call_deferred()

func _attach() -> void:
	# The target may have been freed while the dagger was sinking in: then it just stays put.
	if is_instance_valid(_target) and _target.is_inside_tree():
		reparent(_target, true)
	lodged.emit(_target if is_instance_valid(_target) else null)
