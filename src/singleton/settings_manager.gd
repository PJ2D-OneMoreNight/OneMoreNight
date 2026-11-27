extends Node

## Emitted when the item placement control method changes.
signal control_method_changed(style: LevelMenu.PlacementStyle)

const SETTINGS_PATH: String = "user://settings.cfg"
## Settings file used before audio and controls were merged; read once if the new file is missing.
const LEGACY_AUDIO_SETTINGS_PATH: String = "user://audio_settings.cfg"

# --- Audio ---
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

# --- Controls ---
const CONTROLS_SECTION: String = "controls"
const CONTROL_METHOD_KEY: String = "control_method"
## Saved string names for each placement style, so the file stays readable and stable.
const CONTROL_METHOD_NAMES: Dictionary = {
	LevelMenu.PlacementStyle.CLASSIC: "classic",
	LevelMenu.PlacementStyle.DRAG_AND_DROP: "drag_and_drop",
}

var _config: ConfigFile = ConfigFile.new()
var _control_method: LevelMenu.PlacementStyle = get_default_control_method()


func _ready() -> void:
	_load_settings()


func get_volume(setting: StringName) -> float:
	if not BUS_NAMES.has(setting):
		push_error("SettingsManager: unknown audio setting '%s'." % setting)
		return MAX_VOLUME_PERCENT

	var bus_index := AudioServer.get_bus_index(BUS_NAMES[setting])
	if bus_index < 0:
		push_error("SettingsManager: audio bus '%s' was not found." % BUS_NAMES[setting])
		return MAX_VOLUME_PERCENT

	return roundf(clampf(db_to_linear(AudioServer.get_bus_volume_db(bus_index)) * MAX_VOLUME_PERCENT, 0.0, MAX_VOLUME_PERCENT))


func set_volume(setting: StringName, value: float) -> void:
	if not BUS_NAMES.has(setting):
		push_error("SettingsManager: unknown audio setting '%s'." % setting)
		return
	if not is_finite(value) or value < 0.0 or value > MAX_VOLUME_PERCENT:
		push_error("SettingsManager: volume must be between 0 and 100.")
		return

	var bus_index := AudioServer.get_bus_index(BUS_NAMES[setting])
	if bus_index < 0:
		push_error("SettingsManager: audio bus '%s' was not found." % BUS_NAMES[setting])
		return

	AudioServer.set_bus_volume_db(bus_index, _volume_percent_to_db(value))
	_config.set_value(SETTINGS_SECTION, String(setting), value)
	_save_settings()


## Returns the control method used when none is saved: classic on Android, drag-and-drop elsewhere.
static func get_default_control_method() -> LevelMenu.PlacementStyle:
	if OS.get_name() == "Android":
		return LevelMenu.PlacementStyle.CLASSIC
	return LevelMenu.PlacementStyle.DRAG_AND_DROP


func get_control_method() -> LevelMenu.PlacementStyle:
	return _control_method


func set_control_method(style: LevelMenu.PlacementStyle) -> void:
	if not CONTROL_METHOD_NAMES.has(style):
		push_error("SettingsManager: unknown control method %d." % style)
		return

	_config.set_value(CONTROLS_SECTION, CONTROL_METHOD_KEY, CONTROL_METHOD_NAMES[style])
	_save_settings()
	if style == _control_method:
		return
	_control_method = style
	control_method_changed.emit(style)


func _save_settings() -> void:
	var error := _config.save(SETTINGS_PATH)
	if error != OK:
		push_error("SettingsManager: could not save settings (error %d)." % error)


func _load_settings() -> void:
	var error := _config.load(SETTINGS_PATH)
	if error == ERR_FILE_NOT_FOUND:
		error = _config.load(LEGACY_AUDIO_SETTINGS_PATH)
		if error == OK:
			_save_settings()
	if error == ERR_FILE_NOT_FOUND:
		set_volume(&"master", DEFAULT_MASTER_VOLUME_PERCENT)
		return
	if error != OK:
		push_error("SettingsManager: could not load settings (error %d)." % error)
		return

	_load_audio_settings()
	_load_controls_settings()


func _load_audio_settings() -> void:
	for setting in BUS_NAMES:
		var setting_key := String(setting)
		if not _config.has_section_key(SETTINGS_SECTION, setting_key):
			continue
		var saved_value: Variant = _config.get_value(SETTINGS_SECTION, setting_key)
		if not (saved_value is int or saved_value is float):
			push_error("SettingsManager: saved volume for '%s' is not numeric." % setting)
			continue

		var volume_percent := float(saved_value)
		if not is_finite(volume_percent) or volume_percent < 0.0 or volume_percent > MAX_VOLUME_PERCENT:
			push_error("SettingsManager: saved volume for '%s' must be between 0 and 100." % setting)
			continue

		var bus_index := AudioServer.get_bus_index(BUS_NAMES[setting])
		if bus_index < 0:
			push_error("SettingsManager: audio bus '%s' was not found." % BUS_NAMES[setting])
			continue

		AudioServer.set_bus_volume_db(bus_index, _volume_percent_to_db(volume_percent))


func _load_controls_settings() -> void:
	if not _config.has_section_key(CONTROLS_SECTION, CONTROL_METHOD_KEY):
		return
	var saved_value: Variant = _config.get_value(CONTROLS_SECTION, CONTROL_METHOD_KEY)
	var style: Variant = CONTROL_METHOD_NAMES.find_key(saved_value)
	if style == null:
		push_error("SettingsManager: saved control method '%s' is not valid." % str(saved_value))
		return
	_control_method = style


func _volume_percent_to_db(value: float) -> float:
	if is_zero_approx(value):
		return MIN_VOLUME_DB
	return linear_to_db(value / MAX_VOLUME_PERCENT)
