class_name BloodiedSwapButton
extends Button
## Button on a shelf slot that turns the item on it into its bloodied version (for
## [constant ItemsManager.BLOODIED_SWAP_COST] blood), or back to normal for free.
## Shown by [Inventory] while the item swap menu is open. The amount of blood is
## never shown to the player (only in the debug overlay).

## Font size as a fraction of the button's height.
@export_range(0.1, 1.0) var font_height_ratio: float = 0.55
@export var min_font_size: int = 8
@export var to_bloodied_text: String = "Bloodied"
@export var to_normal_text: String = "Normal"
@export var to_bloodied_tooltip: String = "Soak this item in blood."
@export var to_normal_tooltip: String = "Turn it back into the normal item (free)."


func _ready() -> void:
	resized.connect(_update_font_size)
	_update_font_size()


## Updates the button for [param item_scene]. Hides it when the item has no other version.
func refresh(item_scene: PackedScene) -> void:
	if ItemsManager.get_toggled_version(item_scene) == null:
		hide()
		return
	if ItemsManager.is_bloodied(item_scene):
		text = to_normal_text
		tooltip_text = to_normal_tooltip
		disabled = false
	else:
		text = to_bloodied_text
		tooltip_text = to_bloodied_tooltip
		disabled = DamageManager.get_blood() < ItemsManager.BLOODIED_SWAP_COST
	show()


func _update_font_size() -> void:
	add_theme_font_size_override("font_size", maxi(roundi(size.y * font_height_ratio), min_font_size))
