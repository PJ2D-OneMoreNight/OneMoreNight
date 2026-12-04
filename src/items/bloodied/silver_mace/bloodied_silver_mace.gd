class_name BloodiedSilverMace extends SilverMace
## Bloodied silver mace: double damage to the head, normal damage to the body
## (torso and arms) and half damage to the legs.

@export var head_damage_scale: float = 2.0
@export var body_damage_scale: float = 1.0
@export var legs_damage_scale: float = 0.5

func _on_damage_area_body_entered(body: Node2D) -> void:
	if !can_do_damage:
		return

	var part := body as PlayerPart
	if part == null or !part.player:
		return

	SFX_PITCH.play_sfx_2d(hit_audio)
	part.player.take_damage(DAMAGE * get_part_damage_scale(part), part, multiplier, self)
	lose_durability(HIT_DURABILITY_LOSS)
	can_do_damage = false
	cooldown_timer.start()

func get_part_damage_scale(part: PlayerPart) -> float:
	if part == part.player.head:
		return head_damage_scale
	if part.name.contains("Leg"):
		return legs_damage_scale
	return body_damage_scale
