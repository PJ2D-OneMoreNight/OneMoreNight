@tool
class_name BoardStyleBox
extends StyleBox
## Wooden board with silver corners that keeps its wood grain at any size. Stretching the texture
## smears the grain, so only the frame is stretched and the wood inside is repeated.

@export var texture: Texture2D
## Margins of the frame that keep their size (the corners with the silver ornaments).
@export var frame_margin: Vector2 = Vector2(150, 95)
## Area of [member texture] inside the frame.
@export var inner_region: Rect2 = Rect2(24, 22, 351, 154)
## Part of [member inner_region] that is repeated, away from the shadow next to the frame.
@export var wood_region: Rect2 = Rect2(40, 28, 320, 140)


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if texture == null:
		return
	var texture_size := texture.get_size()
	RenderingServer.canvas_item_add_nine_patch(
		to_canvas_item, rect, Rect2(Vector2.ZERO, texture_size), texture.get_rid(), frame_margin, frame_margin
	)
	var start := rect.position + inner_region.position
	var end := rect.end - (texture_size - inner_region.end)
	_draw_wood(to_canvas_item, Rect2(start, end - start))


## Fills [param area] with copies of the wood, every other one mirrored so that their borders match.
func _draw_wood(to_canvas_item: RID, area: Rect2) -> void:
	var tile := wood_region.size
	for row in ceili(area.size.y / tile.y):
		for column in ceili(area.size.x / tile.x):
			var offset := Vector2(column, row) * tile
			var piece := tile.min(area.size - offset)
			var source := Rect2(wood_region.position, piece)
			var target := Rect2(area.position + offset, piece)
			if column % 2 == 1:
				source.position.x += tile.x - piece.x
				target.size.x = -piece.x
			if row % 2 == 1:
				source.position.y += tile.y - piece.y
				target.size.y = -piece.y
			texture.draw_rect_region(to_canvas_item, target, source)
