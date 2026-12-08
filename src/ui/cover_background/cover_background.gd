@tool
class_name CoverBackground
extends Control
## Draws [member texture] scaled to cover the whole control, keeping its aspect ratio.
## Unlike a TextureRect in "keep aspect covered" mode (always centered), [member alignment]
## picks which part of the texture stays on screen when the screen ratio differs from the texture's.
## E.g. (0.5, 0.0) keeps the top of the picture (a title) and crops the bottom on wide screens.

@export var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()

## Where the texture sits inside the control when it overflows it: (0, 0) keeps the top left
## corner, (1, 1) the bottom right one, (0.5, 0.5) crops evenly on both sides.
@export var alignment: Vector2 = Vector2(0.5, 0.0):
	set(value):
		alignment = value
		queue_redraw()


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	if texture == null:
		return
	var texture_size := texture.get_size()
	var scale_factor := maxf(size.x / texture_size.x, size.y / texture_size.y)
	var draw_size := texture_size * scale_factor
	draw_texture_rect(texture, Rect2((size - draw_size) * alignment, draw_size), false)
