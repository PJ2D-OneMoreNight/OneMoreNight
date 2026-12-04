class_name HolySprinkler extends Item

## Physics layer of the map (layer 2), used to find where the water lands.
const MAP_COLLISION_MASK: int = 2

## Half of the cone opening, in degrees.
@export_range(1.0, 80.0) var spray_half_angle: float = 20.0
## Speed of the water drops (px/s). The damage cone grows/shrinks at this speed.
@export var water_speed: float = 420.0
## Maximum reach of the water when no floor is found.
@export var max_spray_length: float = 640.0
## Width of the trigger area (the sprinkler's own width).
@export var trigger_width: float = 128.0
## Fraction of the map height used as the trigger area height.
@export_range(0.05, 1.0) var trigger_height_ratio: float = 0.25
## Damage dealt to each body part inside the wet part of the cone, per tick.
@export var damage_per_tick: float = 1.0
@export var damage_interval: float = 1.0
## Durability lost per second of spraying (each session is rounded up).
@export var durability_per_second: int = 1
## Keeps spraying this long after the last body part leaves the trigger area.
## Re-entering restarts the count.
@export var min_active_time: float = 1.0
## Extra volume (dB) of the burning sound for each body part hurt in the same
## damage tick, after the first one. The base volume comes from the
## sfx_holy_sprinkler_burning audio bus.
@export var burning_db_per_part: float = 1.0

@onready var back_sprite: Sprite2D = $BackSprite
@onready var front_sprite: Sprite2D = $FrontSprite
@onready var spray: Node2D = $Spray
@onready var particles: GPUParticles2D = $Spray/WaterParticles
@onready var trigger_area: Area2D = $Spray/TriggerArea
@onready var body_collision: CollisionShape2D = $Body/CollisionShape2D
@onready var trigger_shape: CollisionShape2D = $Spray/TriggerArea/CollisionShape2D
@onready var damage_area: Area2D = $Spray/DamageArea
@onready var damage_shape: CollisionShape2D = $Spray/DamageArea/CollisionShape2D
@onready var water: ColorRect = $WaterTank/Water
@onready var _water_full_height: float = water.offset_bottom - water.offset_top
@onready var spray_audio: AudioStreamPlayer2D = $SprayAudio
@onready var burning_audio: AudioStreamPlayer2D = $BurningAudio
@onready var _burning_base_volume_db: float = burning_audio.volume_db

## Time the water level takes to slide to a new durability value.
const WATER_LEVEL_TWEEN_TIME: float = 0.4

var _water_tween: Tween
## This sprinkler's own copy of the spray sound, so toggling its loop doesn't
## affect other sprinklers.
var _spray_stream: AudioStreamWAV

var _spray_length: float = 0.0
var _needs_measure: bool = false
var _spraying: bool = false
## Distance (along the spray axis) of the water front and of its tail.
var _water_front: float = 0.0
var _water_tail: float = 0.0
var _durability_timer: float = 0.0
var _damage_timer: float = 0.0
var _hold_timer: float = 0.0
var _parts_in_trigger: Array[PlayerPart] = []

func _init() -> void:
	grid_shape = [
		[0, 1, 1, 0],
		[0, 1, 1, 0],
		[1, 1, 1, 1],
		[1, 1, 1, 1],
	]

func _ready() -> void:
	super._ready()
	# Unique resources so several sprinklers don't share shapes/materials.
	trigger_shape.shape = RectangleShape2D.new()
	damage_shape.shape = ConvexPolygonShape2D.new()
	var water_material := (particles.process_material as ParticleProcessMaterial).duplicate() as ParticleProcessMaterial
	water_material.spread = spray_half_angle
	water_material.initial_velocity_min = water_speed
	water_material.initial_velocity_max = water_speed
	particles.process_material = water_material
	particles.emitting = false
	trigger_area.monitoring = false
	damage_area.monitoring = false
	_setup_spray_audio()

## The spray sound loops over the whole file while spraying. Turning the loop
## off (instead of stopping the player) lets the pass that is playing finish.
func _setup_spray_audio() -> void:
	var stream := spray_audio.stream as AudioStreamWAV
	if stream == null:
		return
	_spray_stream = stream.duplicate() as AudioStreamWAV
	_spray_stream.loop_begin = 0
	_spray_stream.loop_end = roundi(_spray_stream.get_length() * _spray_stream.mix_rate)
	_spray_stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	spray_audio.stream = _spray_stream

func _play_spray_audio() -> void:
	if _spray_stream == null:
		return
	_spray_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	# If the last pass is still finishing, turning the loop back on is enough.
	if not spray_audio.playing:
		SFX_PITCH.play_sfx_2d(spray_audio)

func _release_spray_audio() -> void:
	if _spray_stream != null:
		_spray_stream.loop_mode = AudioStreamWAV.LOOP_DISABLED

## One burning sound per damage tick, [member burning_db_per_part] dB louder
## for each extra part burned in that tick.
func _play_burning_audio(burned_parts: int) -> void:
	burning_audio.volume_db = _burning_base_volume_db + burning_db_per_part * (burned_parts - 1)
	SFX_PITCH.play_sfx_2d(burning_audio)

## This item shows its durability as the water level inside the cage instead
## of the regular durability bar. The water is anchored on the bowl side
## (top of the scene, bottom once placed on the ceiling) and drains from the
## other end.
func _update_durability_bar(_show_bar: bool = true) -> void:
	var fraction: float = clampf(float(durability) / float(max_durability), 0.0, 1.0)
	var target_height: float = _water_full_height * fraction
	if _water_tween and _water_tween.is_running():
		_water_tween.kill()
	if not is_inside_tree():
		water.size.y = target_height
		return
	_water_tween = create_tween()
	_water_tween.tween_property(water, "size:y", target_height, WATER_LEVEL_TWEEN_TIME)

func _on_activate() -> void:
	_reset_water()
	if durability <= 0:
		return
	_needs_measure = true

func _on_deactivate() -> void:
	_needs_measure = false
	trigger_area.set_deferred("monitoring", false)
	body_collision.set_deferred("disabled", true)
	damage_area.set_deferred("monitoring", false)
	_parts_in_trigger.clear()
	_reset_water()

func make_sprite() -> void:
	front_sprite.rotation = 0
	back_sprite.rotation = 0

func _on_broken() -> void:
	_stop_spraying()
	trigger_area.set_deferred("monitoring", false)
	_parts_in_trigger.clear()

func _physics_process(delta: float) -> void:
	if _needs_measure:
		_needs_measure = false
		_measure_spray_length()
		# Shapes are only resized here, never while the areas are monitoring.
		trigger_area.set_deferred("monitoring", true)
		damage_area.set_deferred("monitoring", true)

	if _spraying:
		# One durability per full second of spraying.
		_durability_timer += delta
		while _spraying and _durability_timer >= 1.0:
			_durability_timer -= 1.0
			lose_durability(durability_per_second)

	if _spraying:
		_clean_parts_in_trigger()
		if not _parts_in_trigger.is_empty():
			# The hold second only starts counting once every part has left.
			_hold_timer = min_active_time
		else:
			_hold_timer -= delta
			if _hold_timer <= 0.0:
				_end_spray_session()

	_update_water(delta)

	if _water_front - _water_tail > 0.0:
		_damage_timer += delta
		if _damage_timer >= damage_interval:
			_damage_timer -= damage_interval
			_damage_parts_in_water()
	else:
		_damage_timer = 0.0

## Raycasts along the spray direction to find the floor, sizes the trigger
## area and the full damage cone, and fits the particle lifetime to that distance.
func _measure_spray_length() -> void:
	var from: Vector2 = spray.global_position
	var direction: Vector2 = spray.global_transform.basis_xform(Vector2.UP).normalized()
	var query := PhysicsRayQueryParameters2D.create(
		from, from + direction * max_spray_length, MAP_COLLISION_MASK
	)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	_spray_length = max_spray_length
	if not hit.is_empty():
		_spray_length = from.distance_to(hit.position)

	var trigger_height: float = minf(_get_map_height() * trigger_height_ratio, _spray_length)
	(trigger_shape.shape as RectangleShape2D).size = Vector2(trigger_width, trigger_height)
	trigger_shape.position = Vector2(0.0, -trigger_height * 0.5)

	var cone_half_width: float = _spray_length * tan(deg_to_rad(spray_half_angle))
	(damage_shape.shape as ConvexPolygonShape2D).points = PackedVector2Array([
		Vector2.ZERO,
		Vector2(cone_half_width, -_spray_length),
		Vector2(-cone_half_width, -_spray_length),
	])

	# Drops fade out (color ramp) exactly when they reach the floor.
	particles.lifetime = maxf(_spray_length / water_speed, 0.05)

func _get_map_height() -> float:
	var map := get_parent() as TileMapLayer
	if map == null:
		return max_spray_length
	return map.get_used_rect().size.y * CELL_SIZE

func _update_water(delta: float) -> void:
	if _spraying:
		_water_tail = 0.0
		_water_front = minf(_water_front + water_speed * delta, _spray_length)
	elif _water_front > _water_tail:
		_water_tail = minf(_water_tail + water_speed * delta, _water_front)
		if _water_tail >= _water_front:
			_water_front = 0.0
			_water_tail = 0.0

## The damage cone shape never changes while in use (changing it every frame
## crashes Rapier's broad phase). Instead, only parts whose distance along the
## spray axis lies in the wet slice [tail, front] take damage.
func _damage_parts_in_water() -> void:
	var to_cone_local: Transform2D = damage_shape.global_transform.affine_inverse()
	var burned_parts: int = 0
	for body in damage_area.get_overlapping_bodies():
		var part := body as PlayerPart
		if part == null or not is_instance_valid(part.player):
			continue
		var distance: float = -(to_cone_local * part.global_position).y
		if distance < _water_tail or distance > _water_front:
			continue
		part.player.take_damage(damage_per_tick, part, multiplier, self)
		burned_parts += 1
	if burned_parts > 0:
		_play_burning_audio(burned_parts)

func _start_spraying() -> void:
	if _spraying or not active or durability <= 0:
		return
	_spraying = true
	_durability_timer = 0.0
	particles.emitting = true
	_play_spray_audio()

func _stop_spraying() -> void:
	_spraying = false
	particles.emitting = false
	_release_spray_audio()

## Stops spraying and charges the unfinished second, so the durability spent
## in a session is its duration rounded up (2.3 s of spraying costs 3).
func _end_spray_session() -> void:
	_stop_spraying()
	var leftover := _durability_timer
	_durability_timer = 0.0
	if leftover > 0.0 and durability > 0:
		lose_durability(durability_per_second)

func _reset_water() -> void:
	_stop_spraying()
	_water_front = 0.0
	_water_tail = 0.0
	_damage_timer = 0.0
	_durability_timer = 0.0
	_hold_timer = 0.0
	particles.restart()
	particles.emitting = false

## Sprays while at least one player part is inside the trigger area, and for
## [member min_active_time] after the last part leaves. Entering again
## restarts that count.
func _on_trigger_area_body_entered(body: Node2D) -> void:
	var part := body as PlayerPart
	if part == null or not is_instance_valid(part.player):
		return
	if not _parts_in_trigger.has(part):
		_parts_in_trigger.append(part)
	_hold_timer = min_active_time
	_start_spraying()

## Stopping is decided in [method _physics_process], once the hold time is over.
func _on_trigger_area_body_exited(body: Node2D) -> void:
	var part := body as PlayerPart
	if part == null:
		return
	_parts_in_trigger.erase(part)

func _clean_parts_in_trigger() -> void:
	_parts_in_trigger = _parts_in_trigger.filter(
		func(p: PlayerPart) -> bool: return is_instance_valid(p) and p.is_inside_tree()
	)
