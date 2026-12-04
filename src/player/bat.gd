class_name Bat extends Node2D

## Default size the smoke cloud grows to, relative to the bat's own scale.
const SMOKE_SCALE: float = 0.4
## Time the smoke takes to reach its full size. Anything swapped under the smoke should happen after this.
const SMOKE_GROW_TIME: float = 0.2
const SMOKE_FADE_TIME: float = 0.8

@onready var smoke_cloud: Sprite2D = $SmokeCloud
@onready var sprite: AnimatedSprite2D = $Sprite

signal move_ended

## Tweens started by [method fly_to] and [method _puff], so [method stop] can cut them short.
var _fly_tween: Tween
var _smoke_tween: Tween


## Moves to [param pos]. [param smoke_scale] is how big the smoke cloud grows, relative to the bat.
func move_to(pos: Vector2, smoke_scale: float = SMOKE_SCALE):
	sprite.play("default")
	var subtween: Tween = create_tween()
	for i in range(4):
		subtween.tween_property(self, "position:y", pos.y - 10, 0.125)
		subtween.tween_property(self, "position:y", pos.y + 10, 0.125)

	global_position.x = -100
	position.y = pos.y - 10
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:x", pos.x, 1).set_ease(Tween.EASE_OUT)
	tween.tween_subtween(subtween)
	tween.set_parallel(false)
	await tween.finished

	sprite.visible = false
	var smoke_tween := _puff(smoke_scale)
	smoke_tween.tween_callback(
		func ():
			move_ended.emit()
			sprite.stop()
	).set_delay(SMOKE_GROW_TIME)


## Turns into a bat at [param pos] (global position) with a puff of smoke.
## Returns once the smoke is at its biggest and the bat is showing.
## [param smoke_scale] is how big the smoke cloud grows, relative to the bat.
func appear_at(pos: Vector2, smoke_scale: float = SMOKE_SCALE) -> void:
	global_position = pos
	sprite.visible = false
	show()
	# The bat flies off right after, so the smoke must stay behind instead of following it.
	_puff(smoke_scale, true)
	await get_tree().create_timer(SMOKE_GROW_TIME).timeout
	sprite.visible = true
	sprite.play("default")


## Flies in a straight line to [param pos] (global position). Returns once the bat has arrived.
func fly_to(pos: Vector2, duration: float) -> void:
	_fly_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fly_tween.tween_property(self, "global_position", pos, duration)
	await _fly_tween.finished


## Turns back from a bat with a puff of smoke where it is.
## Returns once the smoke is at its biggest and the bat is gone. The smoke then fades out by itself.
## [param smoke_scale] is how big the smoke cloud grows, relative to the bat.
func disappear(smoke_scale: float = SMOKE_SCALE) -> void:
	_puff(smoke_scale)
	await get_tree().create_timer(SMOKE_GROW_TIME).timeout
	sprite.visible = false
	sprite.stop()


## Cuts the bat's animation short and hides it with its smoke.
## A [method fly_to] in progress never returns afterwards, so callers must not wait on it after this.
func stop() -> void:
	for tween in [_fly_tween, _smoke_tween]:
		if tween != null and tween.is_valid():
			tween.kill()
	sprite.stop()
	sprite.visible = false
	smoke_cloud.visible = false
	hide()


## Shows a cloud of smoke on the bat that quickly grows and then fades out.
## [param smoke_scale] is how big the smoke grows, relative to the bat.
## [param stay_behind] leaves the smoke where it was puffed instead of following the bat when it moves.
func _puff(smoke_scale: float = SMOKE_SCALE, stay_behind: bool = false) -> Tween:
	# Set top_level before placing the smoke: Godot does not keep the global transform when it changes.
	smoke_cloud.top_level = stay_behind
	var target_scale := Vector2.ONE * smoke_scale
	if stay_behind:
		# Top level smoke ignores the bat's transform, so it takes the bat's global position and scale itself.
		smoke_cloud.global_position = global_position
		target_scale *= global_scale
		# Its z_index no longer adds up with the bat's either, so put it right above the bat explicitly.
		smoke_cloud.z_as_relative = false
		smoke_cloud.z_index = _get_absolute_z_index() + 1
	else:
		smoke_cloud.position = Vector2.ZERO
		smoke_cloud.z_as_relative = true
		smoke_cloud.z_index = 0
	smoke_cloud.visible = true
	smoke_cloud.scale = Vector2.ZERO
	smoke_cloud.modulate.a = 1
	_smoke_tween = create_tween()
	_smoke_tween.tween_property(smoke_cloud, "scale", target_scale, SMOKE_GROW_TIME).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CIRC)
	_smoke_tween.set_parallel(true)
	_smoke_tween.tween_property(smoke_cloud, "modulate:a", 0, SMOKE_FADE_TIME).set_ease(Tween.EASE_IN_OUT).set_delay(SMOKE_GROW_TIME)
	return _smoke_tween


## Returns the z index the bat is actually drawn at, adding up its parents' while they are relative.
func _get_absolute_z_index() -> int:
	var z := 0
	var item: CanvasItem = self
	while item != null:
		z += item.z_index
		if not item.z_as_relative:
			break
		item = item.get_parent() as CanvasItem
	return z
