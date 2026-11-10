extends Sprite2D

const BLOOD_SPATTER_1 = preload("res://assets/particles/blood_spatter_1.png")
const BLOOD_SPATTER_2 = preload("res://assets/particles/blood_spatter_2.png")
const BLOOD_SPATTER_3 = preload("res://assets/particles/blood_spatter_3.png")
const BLOOD_SPATTER_4 = preload("res://assets/particles/blood_spatter_4.png")

var textures = [
	BLOOD_SPATTER_1,
	BLOOD_SPATTER_2,
	BLOOD_SPATTER_3,
	BLOOD_SPATTER_4,
]

func _ready() -> void:
	texture = get_random_texture()
	scale *= randf_range(0.1, 0.3)
	self_modulate = self_modulate.darkened(randf_range(0.0, 0.3))
	rotation = randf() * PI * 2

func get_random_texture() -> Texture2D:
	return textures[randi_range(0, len(textures)-1)]
