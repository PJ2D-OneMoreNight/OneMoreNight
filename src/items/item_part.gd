class_name ItemPart extends RapierRigidBody2D

@export var item: Item

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if !item:
		push_warning("ItemPart: %s does not have an item!" % name)
