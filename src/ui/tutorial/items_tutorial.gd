class_name ItemsTutorial
extends TutorialBook
## One page per item the player can get, with its name, a clip of it in use, description and placement.

## Recorded clip of each item, named after the item node in snake_case (e.g. holy_sprinkler_sheet.jpg).
const ANIMATION_PATH: String = "res://assets/tutorial/%s_sheet.jpg"

const SURFACE_NAMES: Dictionary[int, String] = {
	Item.PlacementSurface.CEILING: "Ceiling",
	Item.PlacementSurface.WALLS: "Walls",
	Item.PlacementSurface.FLOOR: "Floor",
	Item.PlacementSurface.BACKGROUND: "Background",
}

const SHOW_BLOODIED_TEXT: String = "Show Bloodied"
const SHOW_REGULAR_TEXT: String = "Show Regular"

@onready var bloodied_toggle: Button = $VBox/Footer/BloodiedToggle

## When true, pages show the bloodied version of each item (items without one keep their regular page).
var showing_bloodied: bool = false


func _ready() -> void:
	super._ready()
	bloodied_toggle.pressed.connect(_on_bloodied_toggle_pressed)
	_update_toggle_text()


func _on_bloodied_toggle_pressed() -> void:
	showing_bloodied = not showing_bloodied
	# Both versions list the items in the same order, so the current page keeps showing the same item.
	pages = _build_pages()
	current_page = clampi(current_page, 0, maxi(0, pages.size() - 1))
	_update_page()
	_update_toggle_text()


func _update_toggle_text() -> void:
	bloodied_toggle.text = SHOW_REGULAR_TEXT if showing_bloodied else SHOW_BLOODIED_TEXT


func _build_pages() -> Array[Dictionary]:
	var item_pages: Array[Dictionary] = []
	for regular_scene in ItemsManager.item_change_scenes:
		if regular_scene == null:
			continue
		var item_scene := regular_scene
		if showing_bloodied:
			var bloodied_scene := ItemsManager.get_bloodied_version(regular_scene)
			if bloodied_scene != null:
				item_scene = bloodied_scene
		var item := item_scene.instantiate() as Item
		if item == null:
			push_error("ItemsTutorial: '%s' is not an Item scene." % item_scene.resource_path)
			continue
		var page := {
			"title": String(item.name).capitalize(),
			"text": "%s\n\n[b]Placement:[/b] %s" % [item.description, _describe_placement(item.allowed_surfaces)],
		}
		var animation_path := ANIMATION_PATH % String(item.name).to_snake_case()
		if ResourceLoader.exists(animation_path):
			page["animation"] = animation_path
		else:
			page["icon"] = item.icon_texture
		item_pages.append(page)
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
