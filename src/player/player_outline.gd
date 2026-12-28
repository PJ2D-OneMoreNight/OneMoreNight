class_name PlayerOutline
extends Sprite2D
## Blinking outline around the whole body of the player, to show that she can be moved.
## The body is made of many parts, so its silhouette is drawn once into a texture for the shader.

const OUTLINE_SHADER: Shader = preload("res://resources/shaders/player_outline.gdshader")
## Pixels of the silhouette per pixel of the game, so it stays sharp on big screens.
const RESOLUTION: float = 3.0
## Room around the body for the outline.
const PADDING: float = 6.0


## Takes the silhouette of [param parts] as they are now, inside an area of [param area_size].
func setup(parts: Node2D, area_size: Vector2) -> void:
	var padding := Vector2.ONE * PADDING
	var viewport := SubViewport.new()
	viewport.size = Vector2i((area_size + padding * 2.0) * RESOLUTION)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var to_viewport := Transform2D(0.0, Vector2.ONE * RESOLUTION, 0.0, padding * RESOLUTION)
	for body_part: Node2D in parts.get_children():
		for child in body_part.get_children():
			if child is Sprite2D or child is Polygon2D:
				var copy := child.duplicate() as Node2D
				copy.transform = to_viewport * parts.transform * body_part.transform * (child as Node2D).transform
				viewport.add_child(copy)
	add_child(viewport)

	texture = viewport.get_texture()
	centered = false
	position = -padding
	scale = Vector2.ONE / RESOLUTION
	var outline_material := ShaderMaterial.new()
	outline_material.shader = OUTLINE_SHADER
	material = outline_material
