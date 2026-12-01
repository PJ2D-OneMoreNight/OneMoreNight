class_name BloodiedSpikes extends Spikes
## Bloodied spikes: instead of holding the player and slowing them down, they
## knock the player away and deal, at once, 80% of the damage the regular
## spikes would deal over their whole extension.

## Fraction of the regular spikes' full-extension damage dealt at once.
@export_range(0.0, 2.0, 0.05) var burst_damage_ratio: float = 0.8
@export var knockback_strength: float = 2500.0
## The spikes only stay out long enough to be seen.
@export var extend_duration: float = 0.6

## Parts already struck and players already knocked away in the current extension.
var _struck_parts: Array[PlayerPart] = []
var _knocked_players: Array[Player] = []

## No draining over time and no stuck parts: everything happens on trigger.
func _physics_process(_delta: float) -> void:
	pass

## Damage the regular spikes deal to one part over a full extension
## (initial impale + every damage tick).
func get_burst_damage() -> float:
	var ticks: int = floori(EXTEND_DURATION / damage_timer.wait_time)
	return (INITIAL_IMPALE_DAMAGE + TICK_DAMAGE * ticks) * burst_damage_ratio

## Durability the regular spikes lose over a full extension.
func get_trigger_durability_cost() -> int:
	return roundi(EXTEND_DURATION / DRAIN_INTERVAL) * DRAIN_AMOUNT

func _trigger_spikes() -> void:
	if _state == State.DISABLED:
		return
	_state = State.EXTENDED
	_struck_parts.clear()
	_knocked_players.clear()
	timer.start(extend_duration)
	sprite.play(&"extend")
	SFX_PITCH.play_sfx_2d(stakes_audio)

	_clean_parts()
	for part in _overlapping_parts.duplicate():
		_strike_part(part)

	lose_durability(get_trigger_durability_cost())

func _on_trigger_area_body_entered(body: Node2D) -> void:
	var part := body as PlayerPart
	if part == null or not is_instance_valid(part.player):
		return

	var was_empty := _overlapping_parts.is_empty()
	if not _overlapping_parts.has(part):
		_overlapping_parts.append(part)

	match _state:
		State.READY:
			if was_empty:
				_state = State.TRIGGERING
				timer.start(TRIGGER_DELAY)
			else:
				_trigger_spikes()
		State.EXTENDED:
			_strike_part(part)

## Damages [param part] and knocks its player away, both at most once per extension.
func _strike_part(part: PlayerPart) -> void:
	if not is_instance_valid(part) or not is_instance_valid(part.player):
		return
	if _struck_parts.has(part):
		return
	_struck_parts.append(part)

	var player: Player = part.player
	player.take_damage(get_burst_damage(), part, multiplier, self)
	if not _knocked_players.has(player):
		_knocked_players.append(player)
		player.apply_knockback_direction(
			part, _get_spike_direction(), knockback_strength, 0.1, true
		)

## Direction the spikes point to (the sprite gets rotated with the item).
func _get_spike_direction() -> Vector2:
	var direction: Vector2 = -sprite.global_transform.y
	if direction.is_zero_approx():
		return Vector2.UP
	return direction.normalized()
