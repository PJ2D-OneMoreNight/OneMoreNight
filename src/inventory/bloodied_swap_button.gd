class_name BloodiedSwapButton
extends Button
## Button on a shelf slot that turns the item on it into its bloodied version (for
## [constant ItemsManager.BLOODIED_SWAP_COST] blood), or back to normal for free.
## Shown by [Inventory] while the item swap menu is open. The bloodied button shows,
## inside the drop, how many bloodied items can be bought right now; the amount of
## blood itself is never shown to the player (only in the debug overlay).

## Icon of the button that turns the item bloodied.
@export var to_bloodied_icon: Texture2D
## Icon of the button that cleans the item back to normal.
@export var to_normal_icon: Texture2D
@export var to_bloodied_tooltip: String = "Soak this item in blood."
@export var to_normal_tooltip: String = "Clean it back into the normal item (free)."
## Font size of the number in the drop, as a fraction of the button's height.
@export_range(0.1, 1.0) var font_height_ratio: float = 0.4
@export var min_font_size: int = 8
## Colour of the number while the button can not be pressed.
@export var disabled_count_color: Color = Color(0.6, 0.55, 0.55)

@onready var count_label: Label = $CountLabel


func _ready() -> void:
	resized.connect(_update_font_size)
	_update_font_size()


## How many bloodied items the blood pays for right now.
static func get_affordable_count() -> int:
	return floori(float(DamageManager.get_blood()) / ItemsManager.BLOODIED_SWAP_COST)


## Updates the button for [param item_scene]. Hides it when the item has no other version.
## While [param on_cooldown] it can not be pressed.
func refresh(item_scene: PackedScene, on_cooldown: bool = false) -> void:
	if ItemsManager.get_toggled_version(item_scene) == null:
		hide()
		return
	if ItemsManager.is_bloodied(item_scene):
		icon = to_normal_icon
		count_label.hide()
		tooltip_text = to_normal_tooltip
		disabled = on_cooldown
	else:
		var is_free := DebugManager.is_free_bloodied_enabled()
		var affordable := get_affordable_count()
		icon = to_bloodied_icon
		tooltip_text = to_bloodied_tooltip
		disabled = on_cooldown or (not is_free and affordable < 1)
		count_label.text = "∞" if is_free else str(affordable)
		count_label.modulate = disabled_count_color if disabled else Color.WHITE
		count_label.show()
	show()


func _update_font_size() -> void:
	count_label.add_theme_font_size_override("font_size", maxi(roundi(size.y * font_height_ratio), min_font_size))
