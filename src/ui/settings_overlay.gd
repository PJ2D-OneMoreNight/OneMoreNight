extends Control

const MIN_VOLUME_DB: float = -80.0
const MAX_VOLUME_PERCENT: float = 100.0

@onready var music_slider: HSlider = $Panel/Margin/VBox/AudioControls/MusicRow/MusicSlider
@onready var music_value: Label = $Panel/Margin/VBox/AudioControls/MusicRow/MusicValue
@onready var sfx_slider: HSlider = $Panel/Margin/VBox/AudioControls/SfxRow/SfxSlider
@onready var sfx_value: Label = $Panel/Margin/VBox/AudioControls/SfxRow/SfxValue

var _music_bus_index: int
var _sfx_bus_index: int


func _ready() -> void:
	_music_bus_index = _configure_bus_slider("music", music_slider, music_value)
	_sfx_bus_index = _configure_bus_slider("sfx", sfx_slider, sfx_value)
	music_slider.value_changed.connect(_on_music_volume_changed)
	sfx_slider.value_changed.connect(_on_sfx_volume_changed)


func _configure_bus_slider(bus_name: String, slider: HSlider, value_label: Label) -> int:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		push_error("SettingsOverlay: audio bus '%s' was not found." % bus_name)
		slider.editable = false
		return -1

	var bus_volume := db_to_linear(AudioServer.get_bus_volume_db(bus_index))
	slider.value = roundi(bus_volume * MAX_VOLUME_PERCENT)
	_update_volume_label(value_label, slider.value)
	return bus_index


func _on_music_volume_changed(value: float) -> void:
	_set_bus_volume(_music_bus_index, value, music_value)


func _on_sfx_volume_changed(value: float) -> void:
	_set_bus_volume(_sfx_bus_index, value, sfx_value)


func _set_bus_volume(bus_index: int, value: float, value_label: Label) -> void:
	if bus_index < 0:
		return

	var volume_percent := value / MAX_VOLUME_PERCENT
	var volume_db := MIN_VOLUME_DB if is_zero_approx(volume_percent) else linear_to_db(volume_percent)
	AudioServer.set_bus_volume_db(bus_index, volume_db)
	_update_volume_label(value_label, value)


func _update_volume_label(value_label: Label, value: float) -> void:
	value_label.text = "%d%%" % roundi(value)
