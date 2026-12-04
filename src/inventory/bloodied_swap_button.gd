class_name BloodiedSwapButton
extends Button
## Button on a shelf slot that turns the item on it into its bloodied version (for
## [constant ItemsManager.BLOODIED_SWAP_COST] blood), or back to normal for free.
## Shown by [Inventory] while the item swap menu is open. It only shows an icon:
## the amount of blood is never shown to the player (only in the debug overlay).

## Icon of the button that turns the item bloodied.
@export var to_bloodied_icon: Texture2D
## Icon of the button that cleans the item back to normal.
@export var to_normal_icon: Texture2D
@export var to_bloodied_tooltip: String = "Soak this item in blood."
@export var to_normal_tooltip: String = "Clean it back into the normal item (free)."


## Updates the button for [param item_scene]. Hides it when the item has no other version.
func refresh(item_scene: PackedScene) -> void:
	if ItemsManager.get_toggled_version(item_scene) == null:
		hide()
		return
	if ItemsManager.is_bloodied(item_scene):
		icon = to_normal_icon
		tooltip_text = to_normal_tooltip
		disabled = false
	else:
		icon = to_bloodied_icon
		tooltip_text = to_bloodied_tooltip
		disabled = DamageManager.get_blood() < ItemsManager.BLOODIED_SWAP_COST
	show()
