class_name Bat extends Node2D


@onready var smoke_cloud: Sprite2D = $SmokeCloud
@onready var sprite: AnimatedSprite2D = $Sprite

signal move_ended

## Moves to [param pos].
func move_to(pos: Vector2):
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
	smoke_cloud.visible = true
	smoke_cloud.scale = Vector2.ZERO
	smoke_cloud.modulate.a = 1
	var tween2: Tween = create_tween()
	tween2.tween_property(smoke_cloud, "scale", Vector2.ONE*0.4, 0.2).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CIRC)
	tween2.set_parallel(true)
	tween2.tween_property(smoke_cloud, "modulate:a", 0, 0.8).set_ease(Tween.EASE_IN_OUT).set_delay(0.2)
	tween2.tween_callback(
		func ():
			move_ended.emit()
			sprite.stop()
	).set_delay(0.2)
