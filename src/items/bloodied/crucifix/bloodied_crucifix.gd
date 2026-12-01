class_name BloodiedCrucifix extends Crucifix
## Bloodied crucifix: starts dealing less damage than the regular one, but
## every hit on the player makes the next one hurt more.

@export var starting_damage_scale: float = 0.5
@export var damage_scale_per_hit: float = 0.25

var damage_scale: float = starting_damage_scale

func _on_activate() -> void:
	damage_scale = starting_damage_scale
	super._on_activate()

func _on_trigger_area_body_entered(body: Node2D) -> void:
	if not _collision_active or body is not PlayerPart:
		return

	var part := body as PlayerPart
	if not is_instance_valid(part.player):
		return

	SFX_PITCH.play_sfx_2d(crucifix_audio)
	var outward_direction := part.global_position - vertical_collision.global_position
	if outward_direction.is_zero_approx():
		outward_direction = Vector2.UP
	else:
		outward_direction = outward_direction.normalized()

	part.player.apply_knockback_direction(part, outward_direction, KNOCKBACK_STRENGTH)
	var impact_damage: float = (
		part.mass * part.linear_velocity.length() * IMPACT_DAMAGE_SCALE
	)
	_animate_background_on_hit()
	lose_durability()
	if impact_damage >= MIN_COLLISION_DAMAGE:
		var damage: float = minf(impact_damage, MAX_COLLISION_DAMAGE) * damage_scale
		part.player.take_damage(damage, part, multiplier, self)
	damage_scale += damage_scale_per_hit
