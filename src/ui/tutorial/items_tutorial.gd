class_name ItemsTutorial
extends TutorialBook
## One page per item the player can get, with its name, icon, description and placement.

const SURFACE_NAMES: Dictionary[int, String] = {
	Item.PlacementSurface.CEILING: "Ceiling",
	Item.PlacementSurface.WALLS: "Walls",
	Item.PlacementSurface.FLOOR: "Floor",
	Item.PlacementSurface.BACKGROUND: "Background",
}


func _build_pages() -> Array[Dictionary]:
	var item_pages: Array[Dictionary] = []
	for item_scene in ItemsManager.item_change_scenes:
		if item_scene == null:
			continue
		var item := item_scene.instantiate() as Item
		if item == null:
			push_error("ItemsTutorial: '%s' is not an Item scene." % item_scene.resource_path)
			continue
		item_pages.append({
			"title": String(item.name).capitalize(),
			"icon": item.icon_texture,
			"text": "%s\n\n[b]Placement:[/b] %s" % [item.description, _describe_placement(item.allowed_surfaces)],
		})
		item.free()
	return item_pages


func _describe_placement(allowed_surfaces: int) -> String:
	if allowed_surfaces == Item.ALL_PLACEMENT_SURFACES:
		return "Anywhere"
	var names: PackedStringArray = []
	for surface: int in SURFACE_NAMES:
		if allowed_surfaces & surface:
			names.append(SURFACE_NAMES[surface])
	if names.is_empty():
		return "Nowhere"
	return ", ".join(names)
