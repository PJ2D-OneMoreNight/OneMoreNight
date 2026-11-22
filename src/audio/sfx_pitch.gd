extends RefCounted

const PITCH_POOL: Array[float] = [0.94, 0.97, 1.0, 1.03, 1.06]
const LAST_PITCH_INDEX_META: StringName = &"_sfx_pitch_last_index"


static func play_sfx(player: AudioStreamPlayer, pitch_pool: Array[float] = PITCH_POOL) -> void:
	player.pitch_scale = _next_pitch_scale(player, pitch_pool)
	player.play()


static func play_sfx_2d(player: AudioStreamPlayer2D, pitch_pool: Array[float] = PITCH_POOL) -> void:
	player.pitch_scale = _next_pitch_scale(player, pitch_pool)
	player.play()


static func _next_pitch_scale(player: Node, pitch_pool: Array[float]) -> float:
	var last_pitch_index := int(player.get_meta(LAST_PITCH_INDEX_META, -1))
	var pitch_index := randi_range(0, pitch_pool.size() - 1)
	if pitch_index == last_pitch_index:
		pitch_index = (pitch_index + randi_range(1, pitch_pool.size() - 1)) % pitch_pool.size()
	player.set_meta(LAST_PITCH_INDEX_META, pitch_index)
	return pitch_pool[pitch_index]
