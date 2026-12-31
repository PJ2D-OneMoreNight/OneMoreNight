@tool
class_name ItemTooltip extends PanelContainer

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
		
			title.text = item.name
			description.text = item.description
			item.free()

var tween: Tween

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
