class_name BloodiedJumper extends Jumper
## Bloodied jumper: jumps less when landing in the center and more the closer
## to the corners it is hit.

## Jump force scale when hit right in the center.
@export var center_force_scale: float = 0.8
## Jump force scale when hit at the very edges.
@export var edge_force_scale: float = 1.3

func _on_trigger_area_body_entered(body: Node2D) -> void:
	if !armed:
		return

	var part := body as ItemPart
	if part == null or !part.item:
		return

	SFX_PITCH.play_sfx_2d(jumper_audio)

	if part is PlayerPart: # Player behavior
		var player: Player = (part as PlayerPart).player
		var player_position: Vector2 = player.get_current_global_position()
		var direction := _get_jump_direction(player_position)
		var force: float = JUMP_FORCE * get_force_scale(player_position)
		player.apply_knockback_direction(part, direction, force, 0, true)
		player.register_hit(self)
	else: # Prop behavior
		var direction := _get_jump_direction(part.global_position)
		var force: float = JUMP_FORCE * get_force_scale(part.global_position)
		part.linear_velocity *= 0
		part.apply_central_impulse(part.mass * direction * force * part.gravity_scale)

	_spawn_smoke_particles()
	lose_durability()
	armed = false
	cooldown_timer.start()

	var tween: Tween = create_tween()
	tween.tween_property(sprite, "scale", Vector2(0.25, 0.15), 0.1).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "scale", Vector2(0.2, 0.2), 0.15).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)

func _get_jump_direction(hit_position: Vector2) -> Vector2:
	var direction_side := Vector2(hit_position.x - sprite.global_position.x, 0) * 0.003
	return (Vector2.UP + direction_side).normalized()

## Jump force scale for something hit at [param hit_position]: [member center_force_scale]
## in the middle, growing up to [member edge_force_scale] at the edges.
func get_force_scale(hit_position: Vector2) -> float:
	var half_width: float = get_grid_shape_size().x * CELL_SIZE * 0.5 * absf(global_scale.x)
	if half_width <= 0.0:
		return 1.0
	var t: float = clampf(absf(hit_position.x - sprite.global_position.x) / half_width, 0.0, 1.0)
	return lerpf(center_force_scale, edge_force_scale, t)
