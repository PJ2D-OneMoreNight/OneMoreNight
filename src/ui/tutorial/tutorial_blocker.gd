class_name TutorialBlocker
extends Control
## Full screen control that catches the clicks a tutorial step does not allow.

## When true, only [member usable_rects] can be clicked. Otherwise nothing is blocked.
var blocking: bool = true
## Areas (in viewport coordinates) that stay clickable while [member blocking].
var usable_rects: Array[Rect2] = []


func _has_point(point: Vector2) -> bool:
	if not blocking:
		return false
	for rect in usable_rects:
		if rect.has_point(point):
			return false
	return true
