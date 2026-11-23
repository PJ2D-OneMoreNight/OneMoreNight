class_name ItemAudioPanner extends Node

const SFX_BUS_NAME: StringName = &"sfx"
const ITEM_SFX_BUS_PREFIX: String = "ItemSFX_"

var map: Map
var _audio_pan_sources: Dictionary[int, Dictionary] = {}
var _warned_missing_sfx_bus := false

func _process(_delta: float) -> void:
	_update_item_audio_panning()

func _update_item_audio_panning() -> void:
	if map == null:
		return

	var used_rect := map.get_used_rect()
	if used_rect.size.x <= 0 or used_rect.size.y <= 0:
		return

	var left_cell := used_rect.position
	var right_cell := Vector2i(used_rect.end.x - 1, used_rect.position.y)
	var map_left_x := map.to_global(map.map_to_local(left_cell)).x
	var map_right_x := map.to_global(map.map_to_local(right_cell)).x
	var map_min_x := minf(map_left_x, map_right_x)
	var map_max_x := maxf(map_left_x, map_right_x)
	var map_width := map_max_x - map_min_x
	var active_sources: Dictionary[int, bool] = {}

	for node in map.find_children("*", "AudioStreamPlayer2D", true, false):
		if not is_instance_valid(node):
			continue
		var audio_player := node as AudioStreamPlayer2D
		var instance_id := audio_player.get_instance_id()
		active_sources[instance_id] = true
		if not _ensure_item_audio_pan_source(audio_player):
			continue

		if not _audio_pan_sources.has(instance_id):
			continue

		var pan_effect: AudioEffectPanner = _audio_pan_sources[instance_id]["effect"]
		var source_x := _get_audio_source_x(audio_player)
		var right_percentage := 50.0
		if map_width > 0.0:
			right_percentage = clampf((source_x - map_min_x) / map_width, 0.0, 1.0) * 100.0
		var left_percentage := 100.0 - right_percentage
		pan_effect.pan = (right_percentage - left_percentage) / 100.0

	for key in _audio_pan_sources.keys():
		var instance_id := int(key)
		if active_sources.has(instance_id):
			continue
		_remove_item_audio_pan_source(instance_id)

func _ensure_item_audio_pan_source(audio_player: AudioStreamPlayer2D) -> bool:
	var instance_id := audio_player.get_instance_id()
	if _audio_pan_sources.has(instance_id):
		return true

	var sfx_bus_index := AudioServer.get_bus_index(SFX_BUS_NAME)
	if sfx_bus_index < 0:
		if not _warned_missing_sfx_bus:
			push_warning("ItemAudioPanner: audio bus '%s' was not found; item audio will use its original bus." % SFX_BUS_NAME)
			_warned_missing_sfx_bus = true
		return false

	var bus_name := "%s%d" % [ITEM_SFX_BUS_PREFIX, instance_id]
	while AudioServer.get_bus_index(bus_name) >= 0:
		bus_name += "_"

	AudioServer.add_bus()
	var bus_index := AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(bus_index, bus_name)
	AudioServer.set_bus_send(bus_index, SFX_BUS_NAME)

	var pan_effect := AudioEffectPanner.new()
	AudioServer.add_bus_effect(bus_index, pan_effect)

	_audio_pan_sources[instance_id] = {
		"bus": bus_name,
		"effect": pan_effect,
		"audio_ref": weakref(audio_player),
		"original_bus": audio_player.bus,
		"original_panning_strength": audio_player.panning_strength,
	}
	audio_player.bus = bus_name
	audio_player.panning_strength = 0.0
	return true

func _remove_item_audio_pan_source(instance_id: int) -> void:
	var source_config: Dictionary = _audio_pan_sources[instance_id]
	var audio_player: AudioStreamPlayer2D = source_config["audio_ref"].get_ref()
	if is_instance_valid(audio_player):
		audio_player.bus = source_config["original_bus"]
		audio_player.panning_strength = source_config["original_panning_strength"]

	var bus_index := AudioServer.get_bus_index(source_config["bus"])
	if bus_index >= 0:
		AudioServer.remove_bus(bus_index)
	_audio_pan_sources.erase(instance_id)

func _get_audio_source_x(audio_player: AudioStreamPlayer2D) -> float:
	var ancestor := audio_player.get_parent()
	while ancestor != null and ancestor != map:
		if ancestor is Item:
			return (ancestor as Item).global_position.x
		ancestor = ancestor.get_parent()

	return audio_player.global_position.x

func _exit_tree() -> void:
	for key in _audio_pan_sources.keys():
		_remove_item_audio_pan_source(int(key))
