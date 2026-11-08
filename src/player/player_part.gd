class_name PlayerPart extends ItemPart

@export var player: Player

func _ready() -> void:
	if item and !player:
		player = item
	if player:
		item = player
	if !player:
		push_warning("PlayerPart: %s does not have a player!" % name)
	super._ready()
