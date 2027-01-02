@tool
class_name ItemTooltip extends PanelContainer

## Size of the paper on desktop. It grows in height if its text needs it.
const BASE_SIZE: Vector2 = Vector2(250, 364)

## How much bigger the tooltip (paper, margins and text) is on mobile.
@export_range(1.0, 1.9) var mobile_scale: float = 1.7

@onready var margin_container: MarginContainer = $MarginContainer
@onready var title: RichTextLabel = $MarginContainer/VBoxContainer/Title
@onready var description: RichTextLabel = $MarginContainer/VBoxContainer/Description


@export var item_scene: PackedScene:
	set(new_item_scene):
		item_scene = new_item_scene
		if !is_node_ready():
			return
		if item_scene != null:
			var item = item_scene.instantiate()
			if item is not Item:
				push_error("ItemTooltip: item_scene must be an Item.")
				return
		
			title.text = item.name.capitalize()
			description.text = item.description
			item.free()

var tween: Tween
## Size the tooltip should have on this device.
var target_size: Vector2 = BASE_SIZE

func _ready() -> void:
	if not Engine.is_editor_hint() and _is_mobile():
		enlarge(mobile_scale)

## Not [method StatsOverlay.is_mobile], as that would make the achievements and the items load each other.
func _is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

## Makes the tooltip bigger through its font sizes instead of [member Control.scale], to keep the text sharp.
func enlarge(factor: float) -> void:
	target_size = BASE_SIZE * factor
	size = target_size
	for margin in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin_container.add_theme_constant_override(
			margin, roundi(margin_container.get_theme_constant(margin) * factor)
		)
	for label: RichTextLabel in [title, description]:
		var font_size := roundi(label.get_theme_font_size("normal_font_size") * factor)
		for type in ["normal", "italics", "bold", "bold_italics"]:
			label.add_theme_font_size_override(type + "_font_size", font_size)

func appear(instant: bool = false):
	show()
	if instant:
		modulate.a = 1
		return
	_start_tween(1.0)

func disappear(instant: bool = false):
	if instant:
		modulate.a = 0
		return
	_start_tween(0.0)
	tween.finished.connect(hide, CONNECT_ONE_SHOT)

func _start_tween(target_alpha: float) -> void:
	if tween != null and tween.is_running():
		tween.kill()
	tween = create_tween()
	tween.tween_property(self, "modulate:a", target_alpha, 0.2)
