extends Node
## Slows the whole game down briefly the first time each object hits the player.
## Physics ticks are raised along with the slowdown so the simulation still steps
## every rendered frame and the motion stays smooth.

const SLOW_TIME_SCALE: float = 0.5
## Duration in real (unscaled) seconds.
const SLOW_DURATION: float = 0.5

var _base_physics_ticks: int = 0
var _hit_sources: Dictionary[int, bool] = {}
var _slow_end_msec: int = 0
var _is_slowed: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_base_physics_ticks = Engine.physics_ticks_per_second
	set_process(false)


## Slows the game down if [param source] has not hit the player since the last [method reset].
func register_hit(source: Object) -> void:
	if source == null:
		return
	var source_id := source.get_instance_id()
	if _hit_sources.has(source_id):
		return
	_hit_sources[source_id] = true
	_start_slow_motion()


## Forgets which objects already hit the player and restores normal speed.
func reset() -> void:
	_hit_sources.clear()
	_stop_slow_motion()


func _process(_delta: float) -> void:
	if Time.get_ticks_msec() >= _slow_end_msec:
		_stop_slow_motion()


func _start_slow_motion() -> void:
	_slow_end_msec = Time.get_ticks_msec() + roundi(SLOW_DURATION * 1000.0)
	if _is_slowed:
		return
	_is_slowed = true
	Engine.time_scale = SLOW_TIME_SCALE
	Engine.physics_ticks_per_second = roundi(_base_physics_ticks / SLOW_TIME_SCALE)
	set_process(true)


func _stop_slow_motion() -> void:
	set_process(false)
	if not _is_slowed:
		return
	_is_slowed = false
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = _base_physics_ticks
