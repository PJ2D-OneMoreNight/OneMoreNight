extends Node

const SETTINGS_PATH: String = "user://audio_settings.cfg"
const SETTINGS_SECTION: String = "audio"
const MIN_VOLUME_DB: float = -80.0
const MAX_VOLUME_PERCENT: float = 100.0
const DEFAULT_MASTER_VOLUME_PERCENT: float = 80.0
const BUS_NAMES: Dictionary = {
	&"master": &"Master",
	&"music": &"music",
	&"sfx": &"sfx",
	&"interface": &"interface",
}

var _config: ConfigFile = ConfigFile.new()


func _ready() -> void:
	_load_settings()


func get_volume(setting: StringName) -> float:
	if not BUS_NAMES.has(setting):
		push_error("AudioSettings: unknown audio setting '%s'." % setting)
		return MAX_VOLUME_PERCENT

	var bus_index := AudioServer.get_bus_index(BUS_NAMES[setting])
	if bus_index < 0:
		push_error("AudioSettings: audio bus '%s' was not found." % BUS_NAMES[setting])
		return MAX_VOLUME_PERCENT

	return roundf(clampf(db_to_linear(AudioServer.get_bus_volume_db(bus_index)) * MAX_VOLUME_PERCENT, 0.0, MAX_VOLUME_PERCENT))


func set_volume(setting: StringName, value: float) -> void:
	if not BUS_NAMES.has(setting):
		push_error("AudioSettings: unknown audio setting '%s'." % setting)
		return
	if not is_finite(value) or value < 0.0 or value > MAX_VOLUME_PERCENT:
		push_error("AudioSettings: volume must be between 0 and 100.")
		return

	var bus_index := AudioServer.get_bus_index(BUS_NAMES[setting])
	if bus_index < 0:
		push_error("AudioSettings: audio bus '%s' was not found." % BUS_NAMES[setting])
		return

	AudioServer.set_bus_volume_db(bus_index, _volume_percent_to_db(value))
	_config.set_value(SETTINGS_SECTION, String(setting), value)
	var error := _config.save(SETTINGS_PATH)
	if error != OK:
		push_error("AudioSettings: could not save audio settings (error %d)." % error)


func _load_settings() -> void:
	var error := _config.load(SETTINGS_PATH)
	if error == ERR_FILE_NOT_FOUND:
		set_volume(&"master", DEFAULT_MASTER_VOLUME_PERCENT)
		return
	if error != OK:
		push_error("AudioSettings: could not load audio settings (error %d)." % error)
		return

	for setting in BUS_NAMES:
		var setting_key := String(setting)
		if not _config.has_section_key(SETTINGS_SECTION, setting_key):
			continue
		var saved_value: Variant = _config.get_value(SETTINGS_SECTION, setting_key)
		if not (saved_value is int or saved_value is float):
			push_error("AudioSettings: saved volume for '%s' is not numeric." % setting)
			continue

		var volume_percent := float(saved_value)
		if not is_finite(volume_percent) or volume_percent < 0.0 or volume_percent > MAX_VOLUME_PERCENT:
			push_error("AudioSettings: saved volume for '%s' must be between 0 and 100." % setting)
			continue

		var bus_index := AudioServer.get_bus_index(BUS_NAMES[setting])
		if bus_index < 0:
			push_error("AudioSettings: audio bus '%s' was not found." % BUS_NAMES[setting])
			continue

		AudioServer.set_bus_volume_db(bus_index, _volume_percent_to_db(volume_percent))


func _volume_percent_to_db(value: float) -> float:
	if is_zero_approx(value):
		return MIN_VOLUME_DB
	return linear_to_db(value / MAX_VOLUME_PERCENT)
