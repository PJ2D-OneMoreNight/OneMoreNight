class_name SettingsOverlay extends Control

signal closed

@onready var music_slider: HSlider = $Panel/Margin/VBox/AudioControls/MusicRow/MusicSlider
@onready var music_value: Label = $Panel/Margin/VBox/AudioControls/MusicRow/MusicValue
@onready var master_slider: HSlider = $Panel/Margin/VBox/AudioControls/MasterRow/MasterSlider
@onready var master_value: Label = $Panel/Margin/VBox/AudioControls/MasterRow/MasterValue
@onready var sfx_slider: HSlider = $Panel/Margin/VBox/AudioControls/SfxRow/SfxSlider
@onready var sfx_value: Label = $Panel/Margin/VBox/AudioControls/SfxRow/SfxValue
@onready var interface_slider: HSlider = $Panel/Margin/VBox/AudioControls/InterfaceRow/InterfaceSlider
@onready var interface_value: Label = $Panel/Margin/VBox/AudioControls/InterfaceRow/InterfaceValue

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


func _configure_bus_slider(bus_name: StringName, setting: StringName, slider: HSlider, value_label: Label) -> int:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		push_error("SettingsOverlay: audio bus '%s' was not found." % bus_name)
		slider.editable = false
		return -1

	slider.value = AudioSettings.get_volume(setting)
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

	AudioSettings.set_volume(setting, value)
	_update_volume_label(value_label, value)


func _update_volume_label(value_label: Label, value: float) -> void:
	value_label.text = "%d%%" % roundi(value)

func _on_close_button_pressed() -> void:
	closed.emit()
