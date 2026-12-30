class_name SettingsOverlay extends Control

signal closed

@onready var master_slider: HSlider = $Panel/Margin/VBoxContainer/Settings/LeftControls/AudioControls/MasterRow/MasterSlider
@onready var master_value: Label = $Panel/Margin/VBoxContainer/Settings/LeftControls/AudioControls/MasterRow/MasterValue

@onready var music_slider: HSlider = $Panel/Margin/VBoxContainer/Settings/LeftControls/AudioControls/MusicRow/MusicSlider
@onready var music_value: Label = $Panel/Margin/VBoxContainer/Settings/LeftControls/AudioControls/MusicRow/MusicValue

@onready var sfx_slider: HSlider = $Panel/Margin/VBoxContainer/Settings/LeftControls/AudioControls/SfxRow/SfxSlider
@onready var sfx_value: Label = $Panel/Margin/VBoxContainer/Settings/LeftControls/AudioControls/SfxRow/SfxValue

@onready var interface_slider: HSlider = $Panel/Margin/VBoxContainer/Settings/LeftControls/AudioControls/InterfaceRow/InterfaceSlider
@onready var interface_value: Label = $Panel/Margin/VBoxContainer/Settings/LeftControls/AudioControls/InterfaceRow/InterfaceValue

@onready var fullscreen_check_box: CheckBox = $Panel/Margin/VBoxContainer/Settings/LeftControls/FullscreenCheckBox

@onready var replay_tutorials_button: Button = $Panel/Margin/VBoxContainer/Settings/LeftControls/ReplayTutorialsButton

@onready var classic_controls_button: TextureButton = $Panel/Margin/VBoxContainer/Settings/RightControls/PlacementControls/Classic/ClassicControlsButton
@onready var drag_and_drop_controls_button: TextureButton = $Panel/Margin/VBoxContainer/Settings/RightControls/PlacementControls/DragAndDrop/DragAndDropControlsButton

var _master_bus_index: int
var _music_bus_index: int
var _sfx_bus_index: int
var _interface_bus_index: int


func _ready() -> void:
	_master_bus_index = _configure_bus_slider(&"Master", &"master", master_slider, master_value)
	_music_bus_index = _configure_bus_slider(&"music", &"music", music_slider, music_value)
	_sfx_bus_index = _configure_bus_slider(&"sfx", &"sfx", sfx_slider, sfx_value)
	_interface_bus_index = _configure_bus_slider(&"interface", &"interface", interface_slider, interface_value)
	master_slider.value_changed.connect(_on_master_volume_changed)
	music_slider.value_changed.connect(_on_music_volume_changed)
	sfx_slider.value_changed.connect(_on_sfx_volume_changed)
	interface_slider.value_changed.connect(_on_interface_volume_changed)
	_update_control_method_buttons(SettingsManager.get_control_method())
	_configure_fullscreen_check_box()
	replay_tutorials_button.pressed.connect(_on_replay_tutorials_pressed)
	visibility_changed.connect(_update_replay_tutorials_button)
	_update_replay_tutorials_button()


func _on_replay_tutorials_pressed() -> void:
	TutorialManager.reset()
	_update_replay_tutorials_button()


## Without any tutorial seen there is nothing to replay: they are all going to appear anyway.
func _update_replay_tutorials_button() -> void:
	var can_replay := TutorialManager.has_seen_any()
	replay_tutorials_button.visible = TutorialManager.has_played()
	replay_tutorials_button.disabled = not can_replay
	replay_tutorials_button.text = "Replay tutorials" if can_replay else "Tutorials will play"


func _configure_fullscreen_check_box() -> void:
	if not SettingsManager.can_toggle_fullscreen():
		fullscreen_check_box.hide()
		return
	fullscreen_check_box.set_pressed_no_signal(SettingsManager.is_fullscreen())
	fullscreen_check_box.toggled.connect(SettingsManager.set_fullscreen)
	# Keep the box in sync when the fullscreen key is pressed while the overlay is open.
	SettingsManager.fullscreen_changed.connect(fullscreen_check_box.set_pressed_no_signal)


func _configure_bus_slider(bus_name: StringName, setting: StringName, slider: HSlider, value_label: Label) -> int:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		push_error("SettingsOverlay: audio bus '%s' was not found." % bus_name)
		slider.editable = false
		return -1

	slider.value = SettingsManager.get_volume(setting)
	_update_volume_label(value_label, slider.value)
	return bus_index


func _on_master_volume_changed(value: float) -> void:
	_set_bus_volume(_master_bus_index, &"master", value, master_value)


func _on_music_volume_changed(value: float) -> void:
	_set_bus_volume(_music_bus_index, &"music", value, music_value)


func _on_sfx_volume_changed(value: float) -> void:
	_set_bus_volume(_sfx_bus_index, &"sfx", value, sfx_value)


func _on_interface_volume_changed(value: float) -> void:
	_set_bus_volume(_interface_bus_index, &"interface", value, interface_value)


func _set_bus_volume(bus_index: int, setting: StringName, value: float, value_label: Label) -> void:
	if bus_index < 0:
		return

	SettingsManager.set_volume(setting, value)
	_update_volume_label(value_label, value)


func _update_volume_label(value_label: Label, value: float) -> void:
	value_label.text = "%d%%" % roundi(value)

func _on_close_button_pressed() -> void:
	closed.emit()


func _on_classic_controls_button_toggled(toggled_on: bool) -> void:
	_on_control_method_button_toggled(LevelMenu.PlacementStyle.CLASSIC, toggled_on)


func _on_drag_and_drop_controls_button_toggled(toggled_on: bool) -> void:
	_on_control_method_button_toggled(LevelMenu.PlacementStyle.DRAG_AND_DROP, toggled_on)


## Keeps exactly one control method button pressed and saves the chosen method.
func _on_control_method_button_toggled(style: LevelMenu.PlacementStyle, toggled_on: bool) -> void:
	if toggled_on:
		SettingsManager.set_control_method(style)
	# Turning off the active button is not allowed; re-sync both buttons to the saved method.
	_update_control_method_buttons(SettingsManager.get_control_method())


func _update_control_method_buttons(style: LevelMenu.PlacementStyle) -> void:
	classic_controls_button.set_pressed_no_signal(style == LevelMenu.PlacementStyle.CLASSIC)
	drag_and_drop_controls_button.set_pressed_no_signal(style == LevelMenu.PlacementStyle.DRAG_AND_DROP)
