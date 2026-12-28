class_name Player extends Item

const HIT_BLOOD_PARTICLES = preload("res://src/player/hit_blood_particles.tscn")
const BLOOD_SPATTER = preload("res://src/player/blood_spatter.tscn")

@onready var bat: Bat = $Bat
@onready var head: PlayerPart = $BodyParts/Head
@onready var body_lower: PlayerPart = $BodyParts/BodyLower
@onready var body_parts: Node2D = $BodyParts

## Whether an outline blinks around her, showing that she can be moved.
var highlighted: bool = false:
	set(value):
		highlighted = value
		if _outline != null:
			_outline.visible = highlighted
var _outline: PlayerOutline = null

var is_active: bool = false
var dragged_body: RigidBody2D = null
var drag_offset: Vector2 = Vector2.ZERO
var debug_velocity_overlay: Node2D = null
var damage_taken: float = 0
var total_damage_taken: float = 0
## Multiplies all damage the player takes.
var damage_taken_multiplier: float = 1.0

const VELOCITY_ARROW_SCALE: float = 0.1
const CRIT_MULTIPLIER: float = 0.5
const MAX_REPORTED_CONTACTS: int = 8
const MIN_WALL_COLLISION_DAMAGE: float = 5.0
const MAX_WALL_COLLISION_DAMAGE: float = 40.0
const IMPACT_DAMAGE_SCALE: float = 0.003
const SPAWN_BODY_BLOOD_SPATTER_CHANCE: float = 0.3

var _last_body_velocities: Dictionary[RigidBody2D, Vector2] = {}

## [param resets_idle_timer] is [code]false[/code] for damage that does not mean the player moved.
signal took_damage(damage_take: float, resets_idle_timer: bool)

func _init() -> void:
	grid_shape = [
		[1, 1, 1],
		[1, 1, 1],
		[1, 1, 1],
		[1, 1, 1],
		[1, 1, 1],
		[1, 1, 1],
	]

func _ready() -> void:
	super._ready()
	for body_part in get_body_parts():
		body_part.input_event.connect(_on_body_part_input_event.bind(body_part))
		body_part.contact_monitor = true
		body_part.max_contacts_reported = MAX_REPORTED_CONTACTS
		body_part.body_entered.connect(Callable(self, "_on_body_part_body_entered").bind(body_part))
		_last_body_velocities[body_part] = body_part.linear_velocity
	bat.hide()

	_outline = PlayerOutline.new()
	_outline.visible = highlighted
	add_child(_outline)
	_outline.setup(body_parts, get_grid_shape_size() * CELL_SIZE)

	debug_velocity_overlay = Node2D.new()
	debug_velocity_overlay.name = "DebugVelocityOverlay"
	debug_velocity_overlay.z_index = 100
	debug_velocity_overlay.visible = DebugManager.debug_mode
	debug_velocity_overlay.draw.connect(_on_debug_velocity_draw)
	add_child(debug_velocity_overlay)
	
	DebugManager.debug_mode_toggled.connect(_on_debug_mode_toggled)
	_on_debug_mode_toggled(DebugManager.debug_mode)

# Infinite durability
func lose_durability(_amount: int = 1, _show_bar: bool = false) -> int:
	return durability

func get_body_parts() -> Array[PlayerPart]:
	var res: Array[PlayerPart] = []
	for child in body_parts.get_children():
		if child is PlayerPart:
			res.append(child)
	return res

## True if every body part has stopped moving.
func is_idle() -> bool:
	var parts := get_body_parts()
	if parts.is_empty():
		return false
	for body_part in parts:
		if not body_part.is_idle():
			return false
	return true

func _on_activate() -> void:
	is_active = false
	highlighted = false
	z_index = 100
	
	_start_enter_animation()

func _on_deactivate() -> void:
	is_active = false
	damage_taken_multiplier = 1.0
	_release_dragged_body()
	set_physics_process(false)
	
	for child in get_body_parts():
		child.freeze = true
	# In case the level was reset while the bat was still flying in.
	_set_body_collisions_enabled(true)

func _start_enter_animation() -> void:
	body_parts.hide()
	# Frozen bodies still collide, so nothing should hit the player while it is a bat.
	_set_body_collisions_enabled(false)
	bat.show()
	
	bat.move_to(body_lower.position)

func _on_bat_move_ended() -> void:
	is_active = true
	_on_enter_animation_ended()

func _on_enter_animation_ended() -> void:
	body_parts.show()
	_set_body_collisions_enabled(true)
	
	# Turn on physics
	set_physics_process(true)
	
	for body_part in get_body_parts():
		_last_body_velocities[body_part] = body_part.linear_velocity
		body_part.freeze = false

## Turns the collision shapes of every body part on or off.
func _set_body_collisions_enabled(enabled: bool) -> void:
	for body_part in get_body_parts():
		for child in body_part.get_children():
			if child is CollisionShape2D:
				child.set_deferred("disabled", not enabled)

## damage taken. [param source] is the object that caused the hit, used for the first-hit slow motion.
func take_damage(
	damage: float,
	place: PlayerPart,
	damage_multiplier: float = 1.0,
	source: Object = null,
	resets_idle_timer: bool = true
) -> void:
	register_hit(source)
	_apply_damage(damage, place, INF, damage_multiplier, resets_idle_timer)

## Makes the player take [param amount] more damage per point of damage from now on.
func increase_damage_taken_multiplier(amount: float) -> void:
	damage_taken_multiplier += amount

## Lets [SlowMotion] know [param source] hit the player, even when it deals no damage.
func register_hit(source: Object) -> void:
	if is_active:
		SlowMotion.register_hit(source)

func _apply_damage(
	_damage: float,
	_place: PlayerPart,
	damage_limit: float,
	damage_multiplier: float = 1.0,
	resets_idle_timer: bool = true
) -> void:
	if _place.player != self:
		push_warning("Player: trying to apply damage coming from part not belonging, ignoring...")
		return
	
	var damage_to_apply: float = _damage
	if _place == head:
		damage_to_apply *= 1.0 + CRIT_MULTIPLIER
	var applied_damage: float = clampf(damage_to_apply * damage_multiplier, 0.0, damage_limit)
	applied_damage *= damage_taken_multiplier
	damage_taken += applied_damage
	DamageManager.add_damage(applied_damage)
	#_show_damage_label(_place, applied_damage)
	_spawn_hit_blood_particle(_place)
	if randf() < SPAWN_BODY_BLOOD_SPATTER_CHANCE:
		_place.spawn_blood_spatter(randf() < 0.5)
	_spawn_blood_spatter(_place)
	took_damage.emit(damage_taken, resets_idle_timer)

func _spawn_blood_spatter(body_part: RigidBody2D) -> void:
	var spatter: BloodSpatter = BloodManager.spawn_blood_spatter()
	spatter.randomize_pattern(false)
	
	var parent = get_parent()
	if parent:
		parent.add_child(spatter)
		parent.move_child(spatter, 0)
	else:
		add_child(spatter)
	spatter.global_position = body_part.global_position

func _spawn_hit_blood_particle(body_part: RigidBody2D) -> void:
	var particle: GPUParticles2D = BloodManager.spawn_hit_blood_particle()
	add_child(particle)
	particle.global_position = body_part.global_position
	particle.emitting = true

func _show_damage_label(body_part: RigidBody2D, damage: float) -> void:
	var label := Label.new()
	label.text = "-%.1f" % damage
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.2))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_font_size_override("font_size", 18)
	label.size = Vector2(64.0, 24.0)
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2(0.5, 0.5)
	add_child(label)
	label.global_position = body_part.global_position + Vector2(-32.0, -36.0)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 28.0, 0.8)
	tween.tween_property(label, "scale", Vector2.ONE, 0.2)
	tween.tween_property(label, "modulate", Color.TRANSPARENT, 0.8)
	tween.set_parallel(false)
	tween.tween_callback(label.queue_free)
	
## reset damage
func reset_damage_to_next_level() -> void:
	total_damage_taken += damage_taken
	damage_taken = 0
	
## Returns the current global position of the player, calculated as the mean point between all body parts
func get_current_global_position() -> Vector2:
	var pos: Vector2 = Vector2.ZERO
	var n_parts: int = 0
	
	for child in get_body_parts():
		n_parts += 1
		pos += child.global_position
	
	if n_parts != 0:
		pos = pos / n_parts
	
	return pos

func multiply_velocity(factor: float) -> void:
	for child in get_body_parts():
		child.linear_velocity *= factor
		child.angular_velocity *= factor

func apply_knockback_direction(
	member: PlayerPart,
	direction: Vector2,
	strength: float,
	velocity_factor: float = 0.1,
	uniform: bool = false
) -> void:
	if uniform and (member == null or member.player != self):
		push_warning("Non-uniform knockback requires a target that must be a part of this player.")
		return
	
	var velocity: Vector2 = direction.normalized() * strength
	
	# Defer so we don't touch bodies in the middle of a physics callback
	_do_knockback.call_deferred(member, velocity, velocity_factor, uniform)

func apply_knockback_from(
	member: PlayerPart,
	source_position: Vector2,
	strength: float,
	velocity_factor: float = 0.1,
	uniform: bool = false # Whether or not to apply the knockback equally to all parts
) -> void:
	var direction: Vector2 = get_current_global_position() - source_position
	if direction.is_zero_approx():
		direction = Vector2.UP
	
	apply_knockback_direction(member, direction.normalized(), strength, velocity_factor, uniform)

func _do_knockback(member: PlayerPart, velocity: Vector2, velocity_factor: float = 0.1, uniform: bool = false) -> void:
	for child in get_body_parts():
		child.linear_velocity *= velocity_factor
		if child == member or uniform:
			child.apply_central_impulse(child.mass * velocity * child.gravity_scale)
		else:
			child.apply_central_impulse(child.mass * velocity * child.gravity_scale * 0.1)

func _input(event: InputEvent) -> void:
	if dragged_body != null and event is InputEventMouseButton:
		if event.is_action_released("select_item"):
			_release_dragged_body()

func _process(_delta: float) -> void:
	if DebugManager.debug_mode and debug_velocity_overlay != null and debug_velocity_overlay.visible:
		debug_velocity_overlay.queue_redraw()

func _physics_process(_delta: float) -> void:
	for body_part in get_body_parts():
		_last_body_velocities[body_part] = body_part.linear_velocity

	if not DebugManager.debug_mode:
		return

	if is_active and dragged_body != null and is_instance_valid(dragged_body):
		var target_pos := get_global_mouse_position() + drag_offset
		var to_target := target_pos - dragged_body.global_position
		dragged_body.linear_velocity = to_target * 25.0

func _on_debug_mode_toggled(val: bool) -> void:
	if debug_velocity_overlay != null:
		debug_velocity_overlay.visible = val
		if val:
			debug_velocity_overlay.queue_redraw()

	for child in get_body_parts():
		child.input_pickable = val
	if not val:
		_release_dragged_body()

func _on_body_part_input_event(
	_viewport: Node,
	event: InputEvent,
	_shape_idx: int,
	body_part: RigidBody2D
) -> void:
	if not is_active or not DebugManager.debug_mode:
		return
	if event.is_action_pressed("select_item") and dragged_body == null:
		dragged_body = body_part
		drag_offset = body_part.global_position - get_global_mouse_position()

func _on_body_part_body_entered(body: Node, body_part: RigidBody2D) -> void:
	if not is_active:
		return
	# Bodies in the "walls" group (e.g. the holy sprinkler body) hurt like map walls.
	var hit_wall := body is TileMapLayer or body.is_in_group(&"walls")
	var hit_prop := false
	if body is ItemPart:
		hit_prop = body.item.is_in_group("props")
	if not hit_wall and not hit_prop:
		return

	var previous_velocity: Vector2 = _last_body_velocities.get(body_part, body_part.linear_velocity)
	var impact_damage: float = body_part.mass * (previous_velocity - body_part.linear_velocity).length() * IMPACT_DAMAGE_SCALE
	if impact_damage < MIN_WALL_COLLISION_DAMAGE:
		return
	
	if hit_prop:
		# Props (e.g. the chandelier) only trigger the slow motion once they are destroyed.
		if body.item.lose_durability() <= 0:
			register_hit(body.item)

	_apply_damage(impact_damage, body_part, MAX_WALL_COLLISION_DAMAGE)

func _release_dragged_body() -> void:
	dragged_body = null
	drag_offset = Vector2.ZERO

func _on_debug_velocity_draw() -> void:
	if not DebugManager.debug_mode or debug_velocity_overlay == null:
		return

	var arrow_color := Color(1.0, 0.25, 0.25, 0.95)
	for child in body_parts.get_children():
		if child is RigidBody2D:
			var vel: Vector2 = child.linear_velocity
			if vel.length_squared() < 4.0:
				continue
			var start_pos := debug_velocity_overlay.to_local(child.global_position)
			var end_pos := debug_velocity_overlay.to_local(child.global_position + vel * VELOCITY_ARROW_SCALE)
			_draw_arrow(debug_velocity_overlay, start_pos, end_pos, arrow_color, 2.0)

func _draw_arrow(canvas: CanvasItem, from: Vector2, to: Vector2, color: Color, width: float = 2.0) -> void:
	var diff := to - from
	var length := diff.length()
	if length < 2.0:
		return

	canvas.draw_line(from, to, color, width)

	var dir := diff / length
	var head_length := clampf(length * 0.35, 4.0, 10.0)
	var head_width := head_length * 0.6
	var perp := Vector2(-dir.y, dir.x)

	var head_base := to - dir * head_length
	var left := head_base + perp * head_width
	var right := head_base - perp * head_width

	var points := PackedVector2Array([to, left, right])
	canvas.draw_colored_polygon(points, color)
