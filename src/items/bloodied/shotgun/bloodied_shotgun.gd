class_name BloodiedShotgun extends Shotgun
## Bloodied shotgun: weaker shots with more knockback, plus a small chance of an
## "unstable" shot that deals enough damage to beat the current level and breaks the shotgun.

@export var damage_scale: float = 0.75
@export var knockback_scale: float = 1.5
@export_range(0.0, 1.0) var unstable_shot_chance: float = 0.01
@export var unstable_knockback_scale: float = 3.0
@export var unstable_attack_scale: Vector2 = Vector2.ONE*0.8
## How much louder the unstable shot sounds than a normal one.
@export var unstable_extra_volume_db: float = 5.0

func shoot() -> void:
	if randf() < unstable_shot_chance:
		_shoot_unstable()
		return

	_hit_player(DAMAGE * damage_scale, BLAST_STRENGTH * knockback_scale)
	cooldown_timer.start()
	lose_durability()
	_play_shot_animation()

## Deals the current level's minimum damage threshold in a single shot and breaks the shotgun.
func _shoot_unstable() -> void:
	AchievementManager.unlock(AchievementManager.SHOT_UNSTABLE_ID)
	if not player_parts.is_empty():
		AchievementManager.unlock(AchievementManager.HIT_BY_UNSTABLE_ID)

	var level_threshold: float = DamageManager.get_threshold_for_level(LevelManager.current_level_number)
	_hit_player(level_threshold, BLAST_STRENGTH * unstable_knockback_scale, 1.0)
	lose_durability(durability)
	# No need to restore the volume: this shot always breaks the shotgun.
	shot_audio.volume_db += unstable_extra_volume_db
	_play_shot_animation(unstable_attack_scale)
