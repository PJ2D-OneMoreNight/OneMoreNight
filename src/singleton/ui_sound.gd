extends Node
## Plays the click sound for interface buttons (menus, overlays, settings).
## A button gets the sound when it, or any of its ancestors, is in the
## UI_CLICK_GROUP group. Gameplay buttons are left out on purpose.

const SfxPitch = preload("res://src/audio/sfx_pitch.gd")
const UI_CLICK_GROUP: StringName = &"ui_click"
const CLICK_SOUND: AudioStream = preload("res://assets/sound_effects/button_click.mp3")
const INTERFACE_BUS: StringName = &"interface"
## The click's fundamental is D6 (~1175 Hz). Each pitch drops it onto a note of
## the menu theme's key (B-flat major), well below the original pitch:
## Eb (-11 st), F (-9 st), G (-7 st), Bb (-4 st). Values are 2^(-st/12).
const CLICK_PITCH_POOL: Array[float] = [0.5297, 0.5946, 0.6674]

var _player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.stream = CLICK_SOUND
	_player.bus = INTERFACE_BUS
	_player.max_polyphony = 4
	_player.volume_db = -25
	add_child(_player)

	get_tree().node_added.connect(_on_node_added)
	_register_existing(get_tree().root)


func play_click() -> void:
	SfxPitch.play_sfx(_player, CLICK_PITCH_POOL)


func _register_existing(node: Node) -> void:
	_on_node_added(node)
	for child in node.get_children():
		_register_existing(child)


func _on_node_added(node: Node) -> void:
	if not node is BaseButton or not _wants_click(node):
		return
	var button := node as BaseButton
	if not button.pressed.is_connected(play_click):
		button.pressed.connect(play_click)


func _wants_click(node: Node) -> bool:
	var current := node
	while current != null:
		if current.is_in_group(UI_CLICK_GROUP):
			return true
		current = current.get_parent()
	return false
