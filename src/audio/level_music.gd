extends Node
## Music of the levels: two layers of the same loop (base and auge) that always play in sync.
## While the player places items only the base is heard. Once the run starts the base drops a
## little and the auge comes in. Between levels it fades out for the transit music, and when the
## player leaves the levels (win, lose or give up) it fades back into the menu music.

## Loudness of each layer, from 0 (silent) to 1 (its own volume), while placing items.
const PLACEMENT_BASE_LOUDNESS: float = 1.0
const PLACEMENT_AUGE_LOUDNESS: float = 0.0
## Loudness of each layer while the run is playing.
const RUNNING_BASE_LOUDNESS: float = 0.8
const RUNNING_AUGE_LOUDNESS: float = 1.0
## Quietest loudness used, so converting to decibels never gives -inf.
const MIN_LOUDNESS: float = 0.001

## Seconds of the cross-fade from the menu music into the level music.
@export var start_fade_time: float = 2.0
## Seconds the layers take to change when the run starts or is restarted.
@export var run_fade_time: float = 1.0
## Seconds of the cross-fade from the level music back into the menu music.
@export var menu_fade_time: float = 2.0

## True from [method start] until [method return_to_menu_music].
var _active: bool = false
var _base_loudness: float = 0.0
var _auge_loudness: float = 0.0
## Loudness of both layers together, faded for the transit music and when leaving the levels.
var _presence: float = 0.0
var _layer_fade: Tween
var _presence_fade: Tween
var _menu_fade: Tween

@onready var base: AudioStreamPlayer = $Base
@onready var auge: AudioStreamPlayer = $Auge
@onready var _base_db: float = base.volume_db
@onready var _auge_db: float = auge.volume_db
## The menu music's own volume, so it comes back to it after fading.
@onready var _menu_music_db: float = MenuMusic.volume_db


func _ready() -> void:
	_apply_volumes()


## True while the player is in the levels (the menu music is off).
func is_active() -> bool:
	return _active


## Starts the level music from the beginning with only the base heard, cross-fading from the menu
## music over [param fade_time] seconds. Does nothing if the level music is already on.
func start(fade_time: float = -1.0) -> void:
	if _active:
		return
	_active = true
	if fade_time < 0.0:
		fade_time = start_fade_time
	_fade_out_menu_music(fade_time)
	play_level(fade_time)


## Plays the level music from the beginning with only the base heard, fading in over
## [param fade_time] seconds. Used when a new level comes in after the transit music.
func play_level(fade_time: float) -> void:
	if not _active:
		return
	_kill(_layer_fade)
	_set_base_loudness(PLACEMENT_BASE_LOUDNESS)
	_set_auge_loudness(PLACEMENT_AUGE_LOUDNESS)
	_set_presence(0.0)
	base.play()
	auge.play()
	_fade_presence(1.0, fade_time)


## Fades the level music out over [param fade_time] seconds and stops it, e.g. for the transit music.
func fade_out(fade_time: float) -> void:
	if not _active:
		return
	_fade_presence(0.0, fade_time).finished.connect(_stop_layers)


## Switches the layers to the mix of a running level ([param running]) or of the placement phase.
func set_running(running: bool, fade_time: float = -1.0) -> void:
	if not _active:
		return
	if fade_time < 0.0:
		fade_time = run_fade_time
	var base_target := RUNNING_BASE_LOUDNESS if running else PLACEMENT_BASE_LOUDNESS
	var auge_target := RUNNING_AUGE_LOUDNESS if running else PLACEMENT_AUGE_LOUDNESS
	_kill(_layer_fade)
	_layer_fade = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_layer_fade.tween_method(_set_base_loudness, _base_loudness, base_target, maxf(fade_time, 0.01))
	_layer_fade.tween_method(_set_auge_loudness, _auge_loudness, auge_target, maxf(fade_time, 0.01))


## The player left the levels: cross-fades from the level music to the menu music, which starts
## from the beginning. Does nothing if the level music is not on.
func return_to_menu_music(fade_time: float = -1.0) -> void:
	if not _active:
		return
	_active = false
	if fade_time < 0.0:
		fade_time = menu_fade_time
	_kill(_layer_fade)
	if base.playing:
		_fade_presence(0.0, fade_time).finished.connect(_stop_layers)
	else:
		_kill(_presence_fade)
		_stop_layers()

	_kill(_menu_fade)
	MenuMusic.stream_paused = false
	MenuMusic.volume_db = _menu_music_db + linear_to_db(MIN_LOUDNESS)
	MenuMusic.play()
	_menu_fade = _create_fade_tween(true)
	_menu_fade.tween_method(_set_menu_loudness, 0.0, 1.0, maxf(fade_time, 0.01))


## Fades the menu music out from wherever its volume is now, then stops it at its own volume.
func _fade_out_menu_music(fade_time: float) -> void:
	_kill(_menu_fade)
	if not MenuMusic.playing:
		MenuMusic.volume_db = _menu_music_db
		return
	var start_loudness := minf(db_to_linear(MenuMusic.volume_db - _menu_music_db), 1.0)
	_menu_fade = _create_fade_tween(false)
	_menu_fade.tween_method(_set_menu_loudness, start_loudness, 0.0, maxf(fade_time, 0.01))
	_menu_fade.finished.connect(func() -> void:
		MenuMusic.stop()
		MenuMusic.volume_db = _menu_music_db
	)


func _set_menu_loudness(loudness: float) -> void:
	MenuMusic.volume_db = _menu_music_db + linear_to_db(maxf(loudness, MIN_LOUDNESS))


func _fade_presence(target: float, fade_time: float) -> Tween:
	_kill(_presence_fade)
	_presence_fade = _create_fade_tween(target > _presence)
	_presence_fade.tween_method(_set_presence, _presence, target, maxf(fade_time, 0.01))
	return _presence_fade


func _stop_layers() -> void:
	base.stop()
	auge.stop()


func _set_base_loudness(loudness: float) -> void:
	_base_loudness = loudness
	_apply_volumes()


func _set_auge_loudness(loudness: float) -> void:
	_auge_loudness = loudness
	_apply_volumes()


func _set_presence(presence: float) -> void:
	_presence = presence
	_apply_volumes()


## Loudness is faded evenly rather than decibels, which would make the music almost silent
## within the first moments of a fade out.
func _apply_volumes() -> void:
	base.volume_db = _base_db + linear_to_db(maxf(_base_loudness * _presence, MIN_LOUDNESS))
	auge.volume_db = _auge_db + linear_to_db(maxf(_auge_loudness * _presence, MIN_LOUDNESS))


## Curves that keep the total loudness steady while one music fades in and another fades out.
func _create_fade_tween(fading_in: bool) -> Tween:
	return create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if fading_in else Tween.EASE_IN)


func _kill(tween: Tween) -> void:
	if tween != null:
		tween.kill()
