class_name ItemAudioPanner extends Node
## Pans item sound effects left or right by where their item is on the map. Each audio player
## under the map gets its own bus with a panner effect.

const ITEM_SFX_BUS_PREFIX: String = "ItemSFX_"

var map: Map:
	set(value):
		map = value
		# The map's tiles don't change during a level, so its bounds are read once.
		_map_used_rect = map.get_used_rect() if map != null else Rect2i()
		_audio_players_dirty = true

var _audio_pan_sources: Dictionary[int, Dictionary] = {}
## Audio players under the map. Rebuilt only when an audio player enters or leaves the tree,
## instead of searching the whole map (ragdoll, blood decals, ...) every frame.
## Untyped: an entry can be freed before the next refresh.
var _audio_players: Array = []
var _audio_players_dirty: bool = true
var _map_used_rect: Rect2i = Rect2i()

func _ready() -> void:
	get_tree().node_added.connect(_on_tree_node_changed)
	get_tree().node_removed.connect(_on_tree_node_changed)

func _on_tree_node_changed(node: Node) -> void:
	if node is AudioStreamPlayer2D:
		_audio_players_dirty = true

func _process(_delta: float) -> void:
	_update_item_audio_panning()

func _update_item_audio_panning() -> void:
	if map == null:
		return

	if _audio_players_dirty:
		_refresh_audio_players()

	var used_rect := _map_used_rect
	if used_rect.size.x <= 0 or used_rect.size.y <= 0:
		return

	var left_cell := used_rect.position
	var right_cell := Vector2i(used_rect.end.x - 1, used_rect.position.y)
	var map_left_x := map.to_global(map.map_to_local(left_cell)).x
	var map_right_x := map.to_global(map.map_to_local(right_cell)).x
	var map_min_x := minf(map_left_x, map_right_x)
	var map_max_x := maxf(map_left_x, map_right_x)
	var map_width := map_max_x - map_min_x

	for node in _audio_players:
		if not is_instance_valid(node):
			continue
		var audio_player := node as AudioStreamPlayer2D
		# Only sounds being heard need their pan kept up to date.
		if not audio_player.playing:
			continue
		var source_config: Dictionary = _audio_pan_sources[audio_player.get_instance_id()]
		var pan_effect: AudioEffectPanner = source_config["effect"]
		var source_x := _get_audio_source_x(audio_player, source_config)
		var right_percentage := 50.0
		if map_width > 0.0:
			right_percentage = clampf((source_x - map_min_x) / map_width, 0.0, 1.0) * 100.0
		var left_percentage := 100.0 - right_percentage
		pan_effect.pan = (right_percentage - left_percentage) / 100.0

## Finds the audio players under the map, gives new ones a pan bus and drops the buses of
## players that are gone.
func _refresh_audio_players() -> void:
	_audio_players_dirty = false
	_audio_players.clear()
	var active_sources: Dictionary[int, bool] = {}
	if map != null:
		for node in map.find_children("*", "AudioStreamPlayer2D", true, false):
			var audio_player := node as AudioStreamPlayer2D
			active_sources[audio_player.get_instance_id()] = true
			if _ensure_item_audio_pan_source(audio_player):
				_audio_players.append(audio_player)

	for key in _audio_pan_sources.keys():
		var instance_id := int(key)
		if not active_sources.has(instance_id):
			_remove_item_audio_pan_source(instance_id)

func _ensure_item_audio_pan_source(audio_player: AudioStreamPlayer2D) -> bool:
	var instance_id := audio_player.get_instance_id()
	if _audio_pan_sources.has(instance_id):
		return true

	# The pan bus sends to the player's own bus (e.g. sfx_crucifix), so that
	# bus's volume still applies on top of the panning.
	var target_bus := audio_player.bus
	if AudioServer.get_bus_index(target_bus) < 0:
		return false

	var bus_name := "%s%d" % [ITEM_SFX_BUS_PREFIX, instance_id]
	while AudioServer.get_bus_index(bus_name) >= 0:
		bus_name += "_"

	AudioServer.add_bus()
	var bus_index := AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(bus_index, bus_name)
	AudioServer.set_bus_send(bus_index, target_bus)

	var pan_effect := AudioEffectPanner.new()
	AudioServer.add_bus_effect(bus_index, pan_effect)

	_audio_pan_sources[instance_id] = {
		"bus": bus_name,
		"effect": pan_effect,
		"audio_ref": weakref(audio_player),
		"item": _find_owner_item(audio_player),
		"original_bus": target_bus,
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

## The item the audio player belongs to, or [code]null[/code] if it isn't inside one.
func _find_owner_item(audio_player: AudioStreamPlayer2D) -> Item:
	var ancestor := audio_player.get_parent()
	while ancestor != null and ancestor != map:
		if ancestor is Item:
			return ancestor as Item
		ancestor = ancestor.get_parent()
	return null

func _get_audio_source_x(audio_player: AudioStreamPlayer2D, source_config: Dictionary) -> float:
	var item = source_config["item"]
	if is_instance_valid(item):
		return (item as Item).global_position.x
	return audio_player.global_position.x

func _exit_tree() -> void:
	for key in _audio_pan_sources.keys():
		_remove_item_audio_pan_source(int(key))
