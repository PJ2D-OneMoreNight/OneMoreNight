class_name BloodiedGarlic extends Garlic
## Bloodied garlic bomb: touching it lights a fuse instead of exploding at once.
## While the fuse burns it grows and shrinks [member fuse_pulses] times. When
## [member fuse_timer] ends it blows up in the shape of [member explosion_shape]
## and deals [member damage_multiplier] times the regular damage.

@export var damage_multiplier: float = 2.0
@export var explosion_knockback_speed: float = 3500.0
## Final scale of the explosion sprite (the regular garlic uses 0.25).
@export var explosion_sprite_scale: float = 0.6
@export var explosion_duration: float = 0.25
## Times the bomb grows and shrinks during the fuse (spread over its whole duration).
@export var fuse_pulses: int = 3
## Scale of the bomb at the peak of each pulse, relative to its normal size.
@export var fuse_pulse_scale: float = 1.3

## Physics layers hit by the explosion. Only the player (layer 1), like the
## regular garlic's trigger.
@export_flags_2d_physics var explosion_mask: int = 1

## Only defines the size of the explosion (edit its shape in the scene). It never
## monitors: the blast is a one-off shape query when the fuse ends, because
## monitoring a big area next to the ragdoll and freeing it after the explosion
## made Rapier's CCD panic.
@onready var explosion_shape: CollisionShape2D = $ExplosionArea/CollisionShape2D
## Its wait time is the fuse duration.
@onready var fuse_timer: Timer = $FuseTimer

var _fuse_tween: Tween
var _fuse_lit: bool = false
var _icon_base_scale: Vector2

func _ready() -> void:
	super._ready()
	_icon_base_scale = icon.scale

func _on_deactivate() -> void:
	if is_node_ready():
		_put_out_fuse()

func _on_body_entered(entered_body: Node2D) -> void:
	if _triggered or _fuse_lit:
		return

	var part := entered_body as ItemPart
	if part == null or not is_instance_valid(part.item):
		return

	_light_fuse()

func _light_fuse() -> void:
	_fuse_lit = true
	trigger_area.set_deferred("monitoring", false)
	fuse_timer.start()

	var half_pulse: float = fuse_timer.wait_time / maxi(fuse_pulses, 1) * 0.5
	_fuse_tween = create_tween().set_loops(maxi(fuse_pulses, 1))
	_fuse_tween.tween_property(
		icon, "scale", _icon_base_scale * fuse_pulse_scale, half_pulse
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fuse_tween.tween_property(
		icon, "scale", _icon_base_scale, half_pulse
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

func _put_out_fuse() -> void:
	_fuse_lit = false
	fuse_timer.stop()
	if _fuse_tween:
		_fuse_tween.kill()
	icon.scale = _icon_base_scale

func _on_fuse_timer_timeout() -> void:
	if _triggered:
		return
	_triggered = true
	_put_out_fuse()
	_explode(_query_explosion_bodies())

## Every body inside [member explosion_shape] right now, on [member explosion_mask].
func _query_explosion_bodies() -> Array[Node2D]:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = explosion_shape.shape
	query.transform = explosion_shape.global_transform
	query.collision_mask = explosion_mask
	query.collide_with_areas = false
	query.collide_with_bodies = true

	var bodies: Array[Node2D] = []
	for hit in get_world_2d().direct_space_state.intersect_shape(query, 64):
		var hit_body := hit.get("collider") as Node2D
		if hit_body != null and not bodies.has(hit_body):
			bodies.append(hit_body)
	return bodies

func _explode(bodies: Array[Node2D]) -> void:
	var center: Vector2 = explosion_shape.global_position
	# Closest part of each player inside the blast, so each player is hit only once.
	var player_hits: Dictionary[Player, PlayerPart] = {}

	for hit_body in bodies:
		var part := hit_body as ItemPart
		if part == null or not part.is_inside_tree() or not is_instance_valid(part.item):
			continue
		if part.item == self:
			continue

		if part is PlayerPart:
			var player_part := part as PlayerPart
			if not is_instance_valid(player_part.player):
				continue
			var closest: PlayerPart = player_hits.get(player_part.player)
			if closest == null or (
				part.global_position.distance_to(center)
				< closest.global_position.distance_to(center)
			):
				player_hits[player_part.player] = player_part
		elif part is RigidBody2D and not (part as RigidBody2D).freeze:
			var direction: Vector2 = (part.global_position - center).normalized()
			if direction.is_zero_approx():
				direction = Vector2.UP
			part.linear_velocity *= 0.1
			part.apply_central_impulse(
				part.mass * direction * explosion_knockback_speed * part.gravity_scale * 0.2
			)

	for player in player_hits:
		var hit_part: PlayerPart = player_hits[player]
		player.apply_knockback_from(hit_part, center, explosion_knockback_speed)
		player.take_damage(DAMAGE * damage_multiplier, hit_part, multiplier, self)

	# Breaking it plays the explosion sound and animation (see _on_broken).
	lose_durability(1, false)

## Same as the regular garlic, with a bigger explosion.
func _on_broken() -> void:
	# Breaking greys the item out (see Item.lose_durability): the explosion shows in full color.
	modulate = Color(1, 1, 1, 1)
	SFX_PITCH.play_sfx_2d(explosion_audio)
	icon.show()
	icon.play(&"explode")

	var tween := create_tween()
	tween.set_parallel()
	tween.tween_property(
		explosion, "scale", Vector2.ONE * explosion_sprite_scale, explosion_duration
	)
	tween.tween_property(self, "modulate", Color.TRANSPARENT, explosion_duration).set_delay(0.1).set_ease(Tween.EASE_IN_OUT)
	tween.set_parallel(false)
	tween.tween_callback(_free_after_explosion)

## Unlike the regular garlic, it is only hidden after exploding: freeing its
## areas next to the ragdoll right after the blast may make Rapier's CCD panic.
func _free_after_explosion() -> void:
	hide()
